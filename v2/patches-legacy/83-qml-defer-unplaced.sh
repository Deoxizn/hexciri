#!/usr/bin/env bash
# Hexciri fork patch 83: defer QML compilation for unplaced bar widgets
# when the stock bar is active (upstream PR #20244).
#
# What it does (PR behavior, unchanged): in syncPluginWidgets, when the
# stock bar is active, a widget that is not placed in the bar layout
# skips QML compilation but still registers its metadata, so settings and
# the widget picker see it; it compiles on demand once placed. The guard
# (activeBarId !== defaultBarId) skips deferral entirely under a plugin
# bar, so Nyxiri users get zero benefit and zero risk from this patch,
# and fallback (stock-bar) users get faster startup and less memory.
#
# The two follow-on guards change with it, verbatim from the PR: a
# deferred entry (component null, deferred true) must NOT satisfy the
# "load already in flight" skip, or a later placement would never load
# it; and the "URL unchanged, refresh metadata" fast path must only run
# when a compiled component actually exists.
#
# Fork adaptation: this patch composes with patch 58, which already
# defers unplaced widgets via shell.pluginRegistry.inBar(pluginId) and
# DESTROYS an existing component when a widget becomes unplaced. The
# PR's block is inserted BEFORE patch 58's `var placed` line (not after
# it, where it would be dead code: 58 already `continue`s past unplaced
# widgets). Order of effect:
# - Stock bar active + unplaced: this patch's block runs first. It keeps
#   an already-compiled component (registers it with fresh metadata)
#   instead of destroying it, or marks the entry deferred so a later
#   placement compiles it on demand. Patch 58's block never runs.
# - Plugin bar active (Nyxiri): the guard passes (needed = true) and
#   control falls through to patch 58's block unchanged.
# - Stock bar active + placed: needed = true, falls through to 58 and
#   the normal load path unchanged.
# Requires patch 58's text (the `var placed` line) to be present; if
# that anchor is missing this patch dies loudly rather than silently
# doing nothing. defaultBarId and barEntryConfigured were verified to
# exist in the pinned tarball's shell.qml (lines 192 and 413 at the pin;
# defaultBarId renames to "hexciri.bar" by the installer rename map,
# the property name is unchanged).
#
# Standalone: bash v2/patches/83-qml-defer-unplaced.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Syntax check note: the edited file is QML, not bash, so bash -n
# applies to this script itself, not to shell.qml. The patch validates
# the edit by anchor counts plus a brace-balance check (the insert is
# balanced, so the file's brace delta must be exactly 0). qmllint is
# not installed in this VM; the live-PC check is a shell reload and a
# bar-widget placement round-trip (see the README section).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "83-qml-defer-unplaced.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "83-qml-defer-unplaced.sh: $1" >&2; exit 1; }
CHANGED=0

step "Deferring QML compilation for unplaced bar widgets (PR #20244)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 83 shell.qml edit failed"; }
import sys

root = sys.argv[1]
rel = "shell/shell.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(root + "/" + rel, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot defer unplaced bar widgets" % rel)

# The PR's prerequisites, verified against the pinned tarball: the
# defaultBarId property and the barEntryConfigured() function.
if "readonly property string defaultBarId:" not in s:
    _die("defaultBarId property missing from shell.qml, cannot apply the deferral guard")
if "function barEntryConfigured(pluginId)" not in s:
    _die("barEntryConfigured() missing from shell.qml, cannot apply the deferral guard")

# --- 1. The deferral block, inserted before patch 58's `var placed` line.
# Upstream position is directly after the meta block; in the fork that is
# the line before patch 58's placed check, so this block runs first and
# patch 58's destroy path never runs for stock-bar-unplaced widgets.
ANCHOR = ("        firstParty: !!manifest.__isFirstParty\n"
          "      }\n"
          "\n"
          "      var placed = shell.pluginRegistry.inBar(pluginId)\n")
NEW_BLOCK = ("        firstParty: !!manifest.__isFirstParty\n"
             "      }\n"
             "\n"
             "      // When the stock bar is active, only compile QML components for\n"
             "      // widgets actually placed in the bar layout. Unplaced widgets still\n"
             "      // register their metadata so settings and the widget picker see them,\n"
             "      // and compile on demand once placed. (Patch 58 already defers\n"
             "      // unplaced widgets via inBar(); this stock-bar-only gate runs first\n"
             "      // so it keeps an already-compiled component instead of destroying\n"
             "      // it, and marks the entry deferred so a later placement reloads it.\n"
             "      // Under a plugin bar the gate is skipped entirely and patch 58's\n"
             "      // behavior is unchanged.)\n"
             "      var needed = shell.activeBarId !== shell.defaultBarId || shell.barEntryConfigured(registryKey)\n"
             "      if (!needed) {\n"
             "        if (existing && existing.url === url && existing.component) {\n"
             "          shell.barWidgetRegistry.register(registryKey, existing.component, meta)\n"
             "        } else {\n"
             "          shell.barWidgetRegistry.register(registryKey, null, meta)\n"
             "          if (!existing || existing.url !== url || !existing.deferred)\n"
             "            shell.setPluginWidgetComponent(registryKey, { url: url, component: null, deferred: true })\n"
             "        }\n"
             "        continue\n"
             "      }\n"
             "\n"
             "      var placed = shell.pluginRegistry.inBar(pluginId)\n")

# --- 2. The two follow-on guards, verbatim from the PR. ---
OLD_INFLIGHT = "      if (existing && existing.url === url && !existing.component) continue\n"
NEW_INFLIGHT = "      if (existing && existing.url === url && !existing.component && !existing.deferred) continue\n"
OLD_REFRESH = "      if (existing && existing.url === url && shell.barWidgetRegistry.has(registryKey)) {\n"
NEW_REFRESH = "      if (existing && existing.url === url && existing.component && shell.barWidgetRegistry.has(registryKey)) {\n"


def _replace_once(text, old, new, what):
    if new in text:
        print("%s: already present, skipping" % what)
        return text, False
    if text.count(old) != 1:
        _die("anchor for %s occurs %d times, want exactly 1" % (what, text.count(old)))
    return text.replace(old, new, 1), True


changed_any = False
s, c = _replace_once(s, ANCHOR, NEW_BLOCK, "shell.qml deferral block (PR #20244)")
changed_any = changed_any or c
s, c = _replace_once(s, OLD_INFLIGHT, NEW_INFLIGHT, "shell.qml in-flight guard respects deferred")
changed_any = changed_any or c
s, c = _replace_once(s, OLD_REFRESH, NEW_REFRESH, "shell.qml metadata-refresh guard needs a component")
changed_any = changed_any or c

# --- validation: block present once, guards present once, braces balanced ---
if s.count("var needed = shell.activeBarId !== shell.defaultBarId || shell.barEntryConfigured(registryKey)") != 1:
    _die("deferral guard occurs %d times after the edit, want exactly 1" % s.count("var needed = shell.activeBarId"))
if s.count("deferred: true") != 1:
    _die("deferred marker occurs %d times after the edit, want exactly 1" % s.count("deferred: true"))
if s.count(NEW_INFLIGHT) != 1:
    _die("in-flight guard occurs %d times after the edit, want exactly 1" % s.count(NEW_INFLIGHT))
if s.count(NEW_REFRESH) != 1:
    _die("metadata-refresh guard occurs %d times after the edit, want exactly 1" % s.count(NEW_REFRESH))
if s.count(OLD_INFLIGHT) != 0:
    _die("old in-flight guard survives after the edit")
if s.count(OLD_REFRESH) != 0:
    _die("old metadata-refresh guard survives after the edit")
# The insert is brace-balanced by construction; a nonzero delta means the
# edit cut a block boundary somewhere it should not have.
if s.count("{") != s.count("}"):
    _die("shell.qml braces unbalanced after the edit (%d { vs %d })" % (s.count("{"), s.count("}")))
if "appid: \"omarchy\"" not in s:
    _die("GlobalShortcut appid is no longer omarchy after the edit (rename broke the dispatch namespace)")
if "var placed = shell.pluginRegistry.inBar(pluginId)" not in s:
    _die("patch 58 placed check lost after the edit")

if changed_any:
    with open(root + "/" + rel, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: unplaced bar widgets defer QML compilation under the stock bar in %s (PR #20244)" % rel)
else:
    print("shell.qml QML deferral already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# qmllint when present, warning only (missing Quickshell imports fail it
# even for valid files; patch 14's convention).
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/shell.qml" 2>&1 | head -5 || warn "qmllint reported on shell.qml"
else
  warn "qmllint not found; QML syntax not checked here (brace balance + anchors validated above)"
fi

printf 'qml defer unplaced patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 83: unplaced bar widgets defer QML compilation under the stock bar (PR #20244)"
