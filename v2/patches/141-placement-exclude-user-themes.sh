#!/usr/bin/env bash
# Hexciri fork patch 141: placement verification must not scan
# user-installed themes for omarchy-named files.
#
# The bug (2026-12-04, Devi, dokoz): `hexciri update` to db196fc fails
# at Step 38/68 Verifying placement with:
#   ERROR: files or dirs named omarchy remain in the placed tree:
#   /home/devi/.config/hexciri/themes/aqua-daydream/.omarchy-theme.yml
# The update aborts; the fork is refused placement.
#
# Root cause: the placement verification in install.sh scans
#   find "$HEXCIRI_PATH" "$HOME/.config/hexciri" -iname '*omarchy*'
# That covers ~/.config/hexciri/themes/, where user-installed themes
# live. Every theme cloned from an upstream Omarchy repo ships a
# .omarchy-theme.yml metadata file, so ANY user with an Omarchy theme
# installed trips the hard rule on every update. The fork rename
# (install.sh, "Renaming files and directories") renames that file to
# .hexciri-theme.yml for SHIPPED themes in FORK_OUT, which is why the
# fork-output verification passes, but user themes bypass the fork
# entirely: theme_install clones straight from GitHub into
# ~/.config/hexciri/themes/, so the file keeps its upstream name.
#
# Why not rename the file on install instead: nothing in Hexciri reads
# .omarchy-theme.yml by name (no reference anywhere in the repo), so
# the file is inert where it sits, and renaming a tracked file inside
# a git clone makes the checkout dirty and risks the next
# `git pull --ff-only` restoring it or failing when upstream touches
# it. The theme sync would have to re-rename after every pull. The
# verification is the wrong place to enforce the rule on third-party
# content: its job is to catch the fork rename failing, and user
# themes are not fork output.
#
# The fix (this patch, one edit to install.sh): the placement
# verification prunes ~/.config/hexciri/themes from the find, so
# user-installed themes are never scanned. The shipped themes under
# $HEXCIRI_PATH/themes are still scanned (they are fork output,
# renamed by the fork), and the rest of ~/.config/hexciri is still
# scanned. Existing themes keep working untouched; a theme update
# that reintroduces .omarchy-theme.yml cannot fail a later update.
#
# General fix, not per-theme: no theme name is hardcoded anywhere.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. The edit is a one-line find change
# in the Verifying placement section, which runs after the patch phase,
# so the fixed find is in effect for the same update that lands this
# patch. The fold (same edit in the committed install.sh) is what
# makes it persist: patch 126's git_sync restore reverts install.sh to
# the committed version on every update, and patch 127's skip state
# means this patch does not re-run, so without the fold the fix would
# last exactly one update.
#
# Standalone: bash v2/patches/141-placement-exclude-user-themes.sh [FORK_OUT]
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
# Sim: theme-yml-fix-work/sim.py replays this patch onto a mock
# install.sh carrying the real Verifying placement block and checks:
# bash -n clean, idempotent second run, the find gains the themes
# prune and nothing else changes; and the patched find itself run
# against a mock placed tree: a .omarchy-theme.yml under
# ~/.config/hexciri/themes is ignored, an omarchy-named file anywhere
# else under ~/.config/hexciri or $HEXCIRI_PATH still fails, and the
# shipped themes under $HEXCIRI_PATH/themes are still scanned.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "141-placement-exclude-user-themes.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "141-placement-exclude-user-themes.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: prune user themes from the placement verification ---
step "Excluding user-installed themes from the placement verification (patch 141)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 141 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot exclude user themes from placement verification" % rel)

OLD = """PLACED_BAD="$(find "$HEXCIRI_PATH" "$HOME/.config/hexciri" -iname '*omarchy*' -print 2>/dev/null || true)\""""
NEW = """# User-installed themes are third-party clones, not fork output (patch 141,
# 2026-12-04): every Omarchy theme repo ships a .omarchy-theme.yml, and
# theme install clones straight from GitHub into ~/.config/hexciri/themes,
# so the file keeps its upstream name. Scanning it trips the hard rule on
# every update for anyone with an Omarchy theme installed. Prune it; the
# shipped themes under $HEXCIRI_PATH/themes are still scanned (fork output,
# renamed by the fork), and so is the rest of ~/.config/hexciri. Nothing
# in Hexciri reads .omarchy-theme.yml, so the file is inert where it sits.
PLACED_BAD="$(find "$HEXCIRI_PATH" "$HOME/.config/hexciri" -path "$HOME/.config/hexciri/themes" -prune -o -iname '*omarchy*' -print 2>/dev/null || true)\""""

if NEW.splitlines()[-1] in s:
    print("install.sh placement verification: user-themes prune already present, skipping")
    sys.exit(0)

if s.count(OLD) != 1:
    _die("placement verification anchor not found exactly once in %s (count %d): expected the PLACED_BAD find" % (rel, s.count(OLD)))
s = s.replace(OLD, NEW, 1)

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

print("patched: install.sh placement verification prunes user themes (patch 141)")
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 141 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

info "  placement-exclude-user-themes: Verifying placement no longer scans ~/.config/hexciri/themes"

[ "$CHANGED" = "1" ] || info "  placement-exclude-user-themes: already present, skipping"
