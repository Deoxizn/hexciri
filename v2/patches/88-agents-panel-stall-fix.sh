#!/bin/bash
# Hexciri fork patch 88: stop the agents panel stalling on open
# (upstream PR #20401).
#
# What it does (upstream, verbatim except the adaptations noted below):
#   * shell/plugins/agents/Agent.qml: parse() strips updatedAt before
#     comparing, so a usage rewrite that only bumps the timestamp no
#     longer reassigns Agent.record or triggers a full panel rebuild.
#   * shell/plugins/agents/Main.qml: updateProcess.onExited becomes
#     finishUpdate(), which rescans + reloads, then defers the limits
#     retry and remote sync scheduling with Qt.callLater so an
#     updatedAt-only update (no recordChanged, no dataRevision bump)
#     still pulls remote snapshots and re-arms the retry, without
#     bumping dataRevision.
#   * shell/plugins/agents/Panel.qml: the usage.refreshLimits() +
#     local-models network refresh move ~220 ms past the panel-open
#     animation (openRefresh Timer, stopped on close); AddView becomes
#     a lazy Loader so its fields are not built until the add flow is
#     shown; the two TextFields get named focus helpers called from
#     both onVisibleChanged and Component.onCompleted, so a field that
#     is already visible when its Loader builds still claims focus.
#
# No new agent capability, just a perf fix to shipped UI: the agents
# panel ships in the fork and hexciri-agent-usage-update ships too.
#
# Adaptation notes (vs upstream verbatim):
#   * QML only. The Main.qml hunk was verified against the fork's
#     renamed binary name: updateCommand builds
#     ["hexciri-agent-usage-update"] (renamed by the fork), and the
#     patch does not touch that line.
#   * The fork's AddView visibility is `root.addStage !== "" ||
#     root.blankSlate` (upstream: `!root.indexShown`); the Loader
#     preserves the fork expression for both `active` and the inner
#     AddView's `visible`, instead of importing the upstream one.
#   * The fork's AddView carries `id: addView`, referenced only by the
#     `blocked:` line in the same file; the Loader drops the id (as
#     upstream does) and the `blocked:` line is retargeted at
#     addViewLoader.item, so no dangling reference remains.
#   * No test-file edits: test/shell.d/agents-panel-test.sh is NOT in
#     FORK_OUT (test/ is not an extracted subset), and no existing patch
#     touches tests. The upstream assertions were re-run by hand against
#     the patched files in sim (node harness); see the README section.
#
# Standalone: bash v2/patches/88-agents-panel-stall-fix.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Syntax check note: the edited files are QML, not bash, so the
# end-of-patch check is qmllint when present (warning-only: it cannot
# resolve the qs.* imports outside the running shell). bash -n would
# fail on them by construction and is deliberately not used here.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "88-agents-panel-stall-fix.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "88-agents-panel-stall-fix.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. Agent.qml: strip updatedAt before comparing ---
step "Stripping updatedAt from agents Agent.qml parse"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 88 Agent.qml edit failed"; }
import sys

fork = sys.argv[1]
agent = fork + "/shell/plugins/agents/Agent.qml"

PARSE_OLD = ("  function parse(content) {\n"
             "    var text = String(content || \"\")\n"
             "    if (root.record && text === root.parsedText) return\n"
             "    try {\n"
             "      var parsed = JSON.parse(text)\n"
             "      root.record = parsed && typeof parsed === \"object\" ? parsed : null\n"
             "      root.parsedText = root.record ? text : \"\"\n")
PARSE_NEW = ("  function parse(content) {\n"
             "    var text = String(content || \"\")\n"
             "    // Every usage update stamps a fresh updatedAt even on unchanged records;\n"
             "    // ignore it so unchanged agents don't trigger a full panel rebuild.\n"
             "    // Nothing in the UI reads per-agent record.updatedAt (so it stays at the\n"
             "    // last meaningful change).\n"
             "    var key = text.replace(/\"updatedAt\"\\s*:\\s*\"[^\"]*\"/, \"\")\n"
             "    if (root.record && key === root.parsedText) return\n"
             "    try {\n"
             "      var parsed = JSON.parse(text)\n"
             "      root.record = parsed && typeof parsed === \"object\" ? parsed : null\n"
             "      root.parsedText = root.record ? key : \"\"\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(agent) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: shell/plugins/agents/Agent.qml not in fork output, Agent parse skipped")
    sys.exit(0)

if "updatedAt" in raw and "var key = text.replace" in raw:
    print("Agent.qml updatedAt strip already present, skipping")
else:
    if raw.count(PARSE_OLD) != 1:
        _die('Agent.qml parse anchor occurs %d times, want exactly 1' % raw.count(PARSE_OLD))
    raw = raw.replace(PARSE_OLD, PARSE_NEW, 1)
    with open(agent, "w") as f:
        f.write(raw)
    print("patched: Agent.qml updatedAt strip added")

with open(agent) as f:
    raw = f.read()
for needle in ("var key = text.replace(/\"updatedAt\"\\s*:\\s*\"[^\"]*\"/, \"\")",
               "if (root.record && key === root.parsedText) return",
               "root.parsedText = root.record ? key : \"\""):
    if raw.count(needle) != 1:
        _die('patched Agent.qml lacks %r exactly once (%d)' % (needle, raw.count(needle)))
print("Agent.qml edit verified (updatedAt stripped before compare)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. Main.qml: finishUpdate() with deferred retry + sync ---
step "Adding finishUpdate to agents Main.qml"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 88 Main.qml edit failed"; }
import sys

fork = sys.argv[1]
main = fork + "/shell/plugins/agents/Main.qml"

EXITED_OLD = ("    onExited: {\n"
              "      root.rescanAgents()\n"
              "      root.reloadRecords()\n"
              "      if (root.pendingUpdateKind !== \"\") {\n"
              "        var kind = root.pendingUpdateKind\n"
              "        root.pendingUpdateKind = \"\"\n"
              "        root.runUpdate(kind)\n"
              "      }\n"
              "    }\n")
EXITED_NEW = "    onExited: root.finishUpdate()\n"

UPDATE_CMD_ANCHOR = "  function updateCommand(kind, agentIds) {\n"
FINISH_FN = ("  function finishUpdate() {\n"
             "    rescanAgents()\n"
             "    reloadRecords()\n"
             "    // An update whose records only bumped updatedAt won't emit recordChanged;\n"
             "    // still pull remote sync snapshots and re-arm any advised limits retry once\n"
             "    // the reloaded files land, without bumping dataRevision.\n"
             "    Qt.callLater(function() {\n"
             "      scheduleLimitsRetry()\n"
             "      scheduleSync()\n"
             "    })\n"
             "    if (pendingUpdateKind !== \"\") {\n"
             "      var kind = pendingUpdateKind\n"
             "      pendingUpdateKind = \"\"\n"
             "      runUpdate(kind)\n"
             "    }\n"
             "  }\n"
             "\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(main) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: shell/plugins/agents/Main.qml not in fork output, finishUpdate skipped")
    sys.exit(0)

if "function finishUpdate()" in raw:
    print("Main.qml finishUpdate already present, skipping")
else:
    if raw.count(EXITED_OLD) != 1:
        _die('Main.qml updateProcess onExited anchor occurs %d times, want exactly 1' % raw.count(EXITED_OLD))
    if raw.count(UPDATE_CMD_ANCHOR) != 1:
        _die('Main.qml updateCommand anchor occurs %d times, want exactly 1' % raw.count(UPDATE_CMD_ANCHOR))
    if 'command = ["hexciri-agent-usage-update"]' not in raw:
        _die('Main.qml does not build ["hexciri-agent-usage-update"], refusing to patch against an unexpected rename state')
    if "function scheduleLimitsRetry()" not in raw or "function scheduleSync()" not in raw:
        _die('Main.qml lacks scheduleLimitsRetry/scheduleSync, finishUpdate would call missing functions')
    raw = raw.replace(EXITED_OLD, EXITED_NEW, 1)
    raw = raw.replace(UPDATE_CMD_ANCHOR, FINISH_FN + UPDATE_CMD_ANCHOR, 1)
    with open(main, "w") as f:
        f.write(raw)
    print("patched: Main.qml finishUpdate added")

with open(main) as f:
    raw = f.read()
for needle in ("onExited: root.finishUpdate()",
               "function finishUpdate() {",
               "scheduleLimitsRetry()",
               "scheduleSync()"):
    if raw.count(needle) < 1:
        _die('patched Main.qml lacks %r' % needle)
if raw.count("function finishUpdate() {") != 1:
    _die('patched Main.qml has %d finishUpdate definitions, want 1' % raw.count("function finishUpdate() {"))
print("Main.qml edit verified (onExited delegates to finishUpdate, retry + sync deferred)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. Panel.qml: deferred open refresh, lazy AddView, focus helpers ---
step "Deferring agents panel open refresh and lazy-loading AddView"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 88 Panel.qml edit failed"; }
import sys

fork = sys.argv[1]
panel = fork + "/shell/plugins/agents/Panel.qml"

CLOSE_OLD = ("  onOpenedChanged: if (!opened) {\n"
             "    resetProviderDrag()\n")
CLOSE_NEW = ("  onOpenedChanged: if (!opened) {\n"
             "    openRefresh.stop()\n"
             "    resetProviderDrag()\n")

REFRESH_OLD = ("    usage.refreshLimits()\n"
               "    usage.reloadDefaults()\n"
               "    if (localModelsService) localModelsService.refreshNetwork()\n")
REFRESH_NEW = ("    usage.reloadDefaults()\n"
               "    // Defer the external usage/network refresh past the open animation so\n"
               "    // spawning hexciri-agent-usage-update doesn't compete with rendering it.\n"
               "    openRefresh.restart()\n")

TIMER_ANCHOR = "  // The tailnet has no change signal, so while the panel is open the paired\n"
TIMER_NEW = ("  Timer {\n"
             "    id: openRefresh\n"
             "    interval: Math.max(16, Style.duration(220))\n"
             "    onTriggered: {\n"
             "      if (!root.opened) return\n"
             "      usage.refreshLimits()\n"
             "      if (localModelsService) localModelsService.refreshNetwork()\n"
             "    }\n"
             "  }\n"
             "\n")

BLOCKED_OLD = "      blocked: root.renaming || root.deleteTarget !== null || addView.inputFocused\n"
BLOCKED_NEW = "      blocked: root.renaming || root.deleteTarget !== null || (!!addViewLoader.item && addViewLoader.item.inputFocused)\n"

ADDVIEW_OLD = ("          AddView {\n"
               "            id: addView\n"
               "            visible: root.addStage !== \"\" || root.blankSlate\n"
               "            width: column.width\n"
               "          }\n")
ADDVIEW_NEW = ("          Loader {\n"
               "            id: addViewLoader\n"
               "            active: root.addStage !== \"\" || root.blankSlate\n"
               "            visible: active\n"
               "            width: column.width\n"
               "            sourceComponent: Component {\n"
               "              AddView {\n"
               "                visible: root.addStage !== \"\" || root.blankSlate\n"
               "              }\n"
               "            }\n"
               "          }\n")

NAMEFIELD_OLD = "        onVisibleChanged: if (visible) { text = \"\"; forceActiveFocus() }\n"
NAMEFIELD_NEW = ("        function claimFocus() { if (visible) { text = \"\"; forceActiveFocus() } }\n"
                 "        onVisibleChanged: claimFocus()\n"
                 "        Component.onCompleted: claimFocus()\n")

PASTE_OLD = ("            onVisibleChanged: {\n"
             "              root.pasteFieldItem = visible ? pasteField : null\n"
             "              if (visible) forceActiveFocus()\n"
             "            }\n")
PASTE_NEW = ("            function syncPasteFocus() {\n"
             "              root.pasteFieldItem = visible ? pasteField : null\n"
             "              if (visible) forceActiveFocus()\n"
             "            }\n"
             "            onVisibleChanged: syncPasteFocus()\n"
             "            Component.onCompleted: if (visible) syncPasteFocus()\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(panel) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: shell/plugins/agents/Panel.qml not in fork output, panel stall fix skipped")
    sys.exit(0)

if "id: openRefresh" in raw:
    print("agents Panel.qml open-refresh defer already present, skipping")
else:
    for name, anchor in (("onOpenedChanged close branch", CLOSE_OLD),
                         ("open refresh calls", REFRESH_OLD),
                         ("tailnet survey comment", TIMER_ANCHOR),
                         ("key-catcher blocked", BLOCKED_OLD),
                         ("AddView block", ADDVIEW_OLD),
                         ("addNameField onVisibleChanged", NAMEFIELD_OLD),
                         ("pasteField onVisibleChanged", PASTE_OLD)):
        if raw.count(anchor) != 1:
            _die('agents Panel.qml anchor %s occurs %d times, want exactly 1' % (name, raw.count(anchor)))
    if "addView.inputFocused" in raw and raw.count("addView.inputFocused") != 1:
        _die('agents Panel.qml has %d addView.inputFocused references, want exactly 1 (the blocked line)' % raw.count("addView.inputFocused"))
    raw = raw.replace(CLOSE_OLD, CLOSE_NEW, 1)
    raw = raw.replace(REFRESH_OLD, REFRESH_NEW, 1)
    raw = raw.replace(TIMER_ANCHOR, TIMER_NEW + TIMER_ANCHOR, 1)
    raw = raw.replace(BLOCKED_OLD, BLOCKED_NEW, 1)
    raw = raw.replace(ADDVIEW_OLD, ADDVIEW_NEW, 1)
    raw = raw.replace(NAMEFIELD_OLD, NAMEFIELD_NEW, 1)
    raw = raw.replace(PASTE_OLD, PASTE_NEW, 1)
    with open(panel, "w") as f:
        f.write(raw)
    print("patched: agents Panel.qml open-refresh defer + lazy AddView added")

with open(panel) as f:
    raw = f.read()
for needle in ("id: openRefresh",
               "openRefresh.stop()",
               "openRefresh.restart()",
               "id: addViewLoader",
               "addViewLoader.item.inputFocused",
               "function claimFocus()",
               "function syncPasteFocus()"):
    if raw.count(needle) != 1:
        _die('patched agents Panel.qml lacks %r exactly once (%d)' % (needle, raw.count(needle)))
if "addView.inputFocused" in raw:
    _die('patched agents Panel.qml still references bare addView.inputFocused')
if "usage.refreshLimits()" not in raw:
    _die('patched agents Panel.qml lost usage.refreshLimits()')
print("agents Panel.qml edit verified (deferred refresh + lazy AddView + focus helpers)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. The edited files must still parse ---
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/agents/Agent.qml" || warn "qmllint reported issues on patched Agent.qml (missing Quickshell imports also trip it; see output above)"
  qmllint "$FORK_OUT/shell/plugins/agents/Main.qml" || warn "qmllint reported issues on patched Main.qml (missing Quickshell imports also trip it; see output above)"
  qmllint "$FORK_OUT/shell/plugins/agents/Panel.qml" || warn "qmllint reported issues on patched Panel.qml (missing Quickshell imports also trip it; see output above)"
else
  warn "qmllint not found, skipping QML parse check"
fi

printf 'agents panel stall fix patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 88: agents panel open no longer stalls on usage/network refresh (PR #20401)"
