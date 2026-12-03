#!/usr/bin/env bash
# Hexciri fork patch 109: default HEXCIRI_PATH in hexciri-theme-set so the
# install-time theme apply stops failing with "Theme '<name>' does not exist".
#
# Root cause: install.sh sets HEXCIRI_PATH="/usr/share/hexciri" (line 158)
# but never exports it. The only `export HEXCIRI_PATH` lines in install.sh
# sit inside heredocs (hexciri-compat.sh content, /etc/profile.d/hexciri.sh
# content), so they are written to files, never executed. The installer
# invokes hexciri-theme-set (line 4334) with no HEXCIRI_PATH= prefix, so
# the child sees HEXCIRI_PATH unset and computes
# HEXCIRI_THEMES_PATH="$HEXCIRI_PATH/themes" = "/themes". The existence
# check then fails for every theme, theme-set exits 1, the installer warns
# "not fatal" and continues, and the fresh install finishes with no theme
# staged (no theme.name) and no background link. First boot has no
# wallpaper until a manual reselect, whose login env DOES export
# HEXCIRI_PATH (via /etc/profile.d/hexciri.sh), so it works. The SDDM and
# icons-list calls are unaffected only because they carry an explicit
# HEXCIRI_PATH="$HEXCIRI_PATH" prefix (install.sh lines 4372, 3208).
#
# Fix: default HEXCIRI_PATH in hexciri-theme-set itself, and export it so
# the theme-set-* helpers it spawns see the same path. A caller that
# already sets HEXCIRI_PATH is untouched (the :- default only fires when
# unset or empty). This matches the existing pattern in the same file
# (HEXCIRI_PACKAGED_THEMES_PATH defaults to /usr/share/hexciri/themes)
# and in hexciri-shell, which defaults HEXCIRI_PATH. No install.sh edit:
# the compact-output work is editing install.sh directly right now.
#
# Standalone: bash v2/patches/109-theme-set-hexciri-path-default.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "109-theme-set-hexciri-path-default.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "109-theme-set-hexciri-path-default.sh: $1" >&2; exit 1; }
CHANGED=0

# --- Default + export HEXCIRI_PATH in bin/hexciri-theme-set ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern).
step "Defaulting HEXCIRI_PATH in hexciri-theme-set (patch 109)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 109 theme-set edit failed"; }
import sys

root = sys.argv[1]
rel = "bin/hexciri-theme-set"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(root + "/" + rel, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot default HEXCIRI_PATH" % rel)

# Anchor on the USER_THEMES_PATH / HEXCIRI_THEMES_PATH pair at the top of
# the script. No other file in the fork sets HEXCIRI_THEMES_PATH, and the
# pair is unique inside theme-set.
ANCHOR = ('USER_THEMES_PATH="$HOME/.config/hexciri/themes"\n'
          'HEXCIRI_THEMES_PATH="$HEXCIRI_PATH/themes"\n')
NEW = ('USER_THEMES_PATH="$HOME/.config/hexciri/themes"\n'
       '# HEXCIRI_PATH is set by install.sh but never exported, so a theme-set\n'
       '# run from the installer (fresh install, update) sees it unset and\n'
       '# resolves themes from "/themes" instead of /usr/share/hexciri/themes:\n'
       '# the default theme apply fails with "Theme \'<name>\' does not exist"\n'
       '# and the install finishes with no theme staged and no background link.\n'
       '# Default it here, and export it so the theme-set-* helpers see the\n'
       '# same path. A caller that already sets HEXCIRI_PATH is untouched.\n'
       'HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"\n'
       'export HEXCIRI_PATH\n'
       'HEXCIRI_THEMES_PATH="$HEXCIRI_PATH/themes"\n')

if NEW in s:
    print("theme-set HEXCIRI_PATH default already present, skipping")
else:
    if s.count(ANCHOR) != 1:
        _die('theme-set HEXCIRI_PATH anchor occurs %d times, want exactly 1' % s.count(ANCHOR))
    s = s.replace(ANCHOR, NEW, 1)
    if s.count('HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"') != 1:
        _die('theme-set HEXCIRI_PATH default occurs %d times after the edit, want exactly 1' % s.count('HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"'))
    if s.count('export HEXCIRI_PATH') != 1:
        _die('theme-set HEXCIRI_PATH export occurs %d times after the edit, want exactly 1' % s.count('export HEXCIRI_PATH'))
    with open(root + "/" + rel, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: HEXCIRI_PATH default + export added to %s" % rel)
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched theme-set must still parse, default present once ---
bash -n "$FORK_OUT/bin/hexciri-theme-set" || die "bin/hexciri-theme-set fails bash -n after the HEXCIRI_PATH default"
grep -q 'HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the HEXCIRI_PATH default"
grep -q '^export HEXCIRI_PATH$' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the HEXCIRI_PATH export"
[ "$(grep -c 'HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"' "$FORK_OUT/bin/hexciri-theme-set")" = "1" ] || die "theme-set HEXCIRI_PATH default occurs more than once"
[ "$(grep -c '^export HEXCIRI_PATH$' "$FORK_OUT/bin/hexciri-theme-set")" = "1" ] || die "theme-set HEXCIRI_PATH export occurs more than once"
grep -q 'HEXCIRI_THEMES_PATH="$HEXCIRI_PATH/themes"' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the HEXCIRI_THEMES_PATH assignment"
[ -x "$FORK_OUT/bin/hexciri-theme-set" ] || die "bin/hexciri-theme-set is not executable"

printf 'theme-set HEXCIRI_PATH default patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 109: hexciri-theme-set defaults + exports HEXCIRI_PATH (install-time theme apply no longer fails)"
