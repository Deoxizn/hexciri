#!/usr/bin/env bash
# Hexciri fork patch 142: preserve a user-installed theme across updates.
#
# The bug (2026-12-04, Devi, dokoz): after the update to db196fc (the
# consolidation) and patch 141, Devi's theme reverted to Catppuccin (the
# default) and he had to reset it manually to pastelppuccin. Updates are
# supposed to preserve the user's theme.
#
# Root cause: the installer's theme logic only looks at the SHIPPED
# themes dir, $HEXCIRI_PATH/themes, but user-installed themes live in
# ~/.config/hexciri/themes. Two places:
#   1. current_theme_name() (install.sh ~664) reads
#      ~/.local/state/hexciri/current/theme.name and returns the name
#      ONLY if [ -d "$HEXCIRI_PATH/themes/$_t" ]. For a user theme
#      (pastelppuccin, installed by `hexciri theme install`, which
#      clones into ~/.config/hexciri/themes), that dir does not exist,
#      so current_theme_name() fails and the re-run falls back to
#      DEFAULT_THEME, the first theme dir alphabetically under
#      $HEXCIRI_PATH/themes, which is Catppuccin.
#   2. The _theme_skip check (install.sh ~4578) compares
#      "$HEXCIRI_PATH/themes/$APPLY_THEME/colors.toml" to the staged
#      colors.toml, so even if APPLY_THEME were the user theme, the
#      skip could never fire for it either.
# theme-set itself already resolves both dirs (bin/hexciri-theme-set,
# theme_set(): `for base in "$HOME/.config/hexciri/themes/$THEME_NAME"
# "$HEXCIRI_PATH/themes/$THEME_NAME"`), so the installer was the only
# place that did not.
#
# Why it reverted now and not on earlier updates: on most updates the
# theme step is skipped entirely (re-apply mode: "theme... skipped,
# none of their inputs changed"). The consolidation changed
# theme-related patches (51, 53, 103, 104), which invalidated the
# theme step's fingerprint, so the db196fc/1e5d4db update ran a full
# install where the theme step executed. When it executed,
# current_theme_name() failed for pastelppuccin and it fell back to
# Catppuccin. Any future update that invalidates the theme step's
# fingerprint would do the same again, so this is a recurring defect,
# not a one-time migration.
#
# The fix (this patch, two edits to install.sh):
#   1. current_theme_name() also accepts the theme when it exists
#      under ~/.config/hexciri/themes/ (user dir, checked second,
#      shipped dir first, matching theme-set's order).
#   2. The _theme_skip colors.toml comparison also accepts the user
#      themes dir.
# General fix, not per-theme: no theme name is hardcoded anywhere.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. The fold (same edits in the
# committed install.sh) is what makes it persist: patch 126's git_sync
# restore reverts install.sh to the committed version on every update,
# and patch 127's skip state means this patch does not re-run, so
# without the fold the fix would last exactly one update.
#
# Standalone: bash v2/patches/142-theme-preserve-user.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from the installer dir is warned
#   and skipped (partial sim trees); a present file whose anchor is
#   not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
#
# Sim: theme-preserve-user-work/sim.py replays this patch onto the
# real install.sh and checks: bash -n clean, idempotent second run,
# both edits land exactly once and nothing else changes, and the
# patched functions behave correctly in a bash harness with mock
# theme dirs (shipped theme resolves, user theme resolves, missing
# theme fails, empty theme.name fails, skip check matches shipped
# colors.toml, matches user colors.toml, mismatches when neither
# matches).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "142-theme-preserve-user.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "142-theme-preserve-user.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: current_theme_name() must resolve user themes too ---
step "Preserving user-installed themes across updates (patch 142)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 142 install.sh edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]
rel = "install.sh"
path = os.path.join(install_dir, rel)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in installer dir, cannot preserve user themes" % rel)

# Edit 1: current_theme_name() also accepts ~/.config/hexciri/themes.
OLD1 = """  if [ -n "$_t" ] && [ -d "$HEXCIRI_PATH/themes/$_t" ]; then"""
NEW1 = """  # User-installed themes live in ~/.config/hexciri/themes (patch 142,
  # 2026-12-04): theme-set checks that dir first and theme-install clones
  # into it, but this only looked at the shipped $HEXCIRI_PATH/themes, so
  # a user theme (e.g. pastelppuccin) never resolved here and every
  # re-run that reached the theme step fell back to the default.
  if [ -n "$_t" ] && { [ -d "$HEXCIRI_PATH/themes/$_t" ] || [ -d "$HOME/.config/hexciri/themes/$_t" ]; }; then"""

# Edit 2: the _theme_skip colors.toml comparison also accepts the user dir.
OLD2 = """ && cmp -s "$HEXCIRI_PATH/themes/$APPLY_THEME/colors.toml" "$HOME/.local/state/hexciri/current/theme/colors.toml" 2>/dev/null; then"""
NEW2 = """ && { cmp -s "$HEXCIRI_PATH/themes/$APPLY_THEME/colors.toml" "$HOME/.local/state/hexciri/current/theme/colors.toml" 2>/dev/null || cmp -s "$HOME/.config/hexciri/themes/$APPLY_THEME/colors.toml" "$HOME/.local/state/hexciri/current/theme/colors.toml" 2>/dev/null; }; then"""

for tag, old, new in (("current_theme_name", OLD1, NEW1), ("_theme_skip colors.toml", OLD2, NEW2)):
    if new.splitlines()[-1] in s:
        print("install.sh %s: user-themes dir already present, skipping" % tag)
        continue
    if s.count(old) != 1:
        _die("%s anchor not found exactly once in %s (count %d)" % (tag, rel, s.count(old)))
    s = s.replace(old, new, 1)
    print("patched: install.sh %s accepts ~/.config/hexciri/themes (patch 142)" % tag)

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, stat.S_IMODE(os.stat(path).st_mode))
    os.replace(tmp, path)
except OSError as e:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    _die("could not write %s atomically: %s" % (rel, e))
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 142 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

info "  theme-preserve-user: current_theme_name() and the theme-skip check now resolve ~/.config/hexciri/themes"

[ "$CHANGED" = "1" ] || info "  theme-preserve-user: already present, skipping"
