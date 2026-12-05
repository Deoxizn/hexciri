#!/usr/bin/env bash
# Hexciri fork patch 136: install the repo bins during placement.
#
# Root cause (2026-12-04, Devi, dokoz): git sync fails every update
# ("Git sync failed, trying tarball download...") even though patch 126
# made git_sync restore the dirty patch-time artifacts before pull.
# The installed wrapper at /usr/share/hexciri/bin/hexciri-update-hexciri
# never gains 126's fix. It is only ever updated by install.sh
# --light-sync, which copies $HEXCIRI_REPO_ROOT/v2/hexciri-update-hexciri
# to /usr/share/hexciri/bin/. The full install and --re-apply placement
# only ever copies FORK_OUT/bin/, which never contains the repo wrapper
# (it is a repo file, v2/hexciri-update-hexciri, not an upstream bin).
# And light-sync only runs when the fork fingerprint is unchanged, but
# patch 126 itself changes patch_fingerprint (v2/hexciri-update-hexciri
# is in it), so light-sync can never fire for the update that lands
# 126. Catch-22: the fix that would let git sync succeed can never
# reach the wrapper that runs git sync.
#
# The fix: during placement (which runs on full install and --re-apply,
# after the patch phase, so patch 126 has already edited the repo
# wrapper in the tree), copy the repo bins from $HEXCIRI_REPO_ROOT/v2/
# to /usr/share/hexciri/bin/, atomically (temp file in the bin dir +
# rename) so a running wrapper keeps reading the old inode. Only copies
# when the content differs. This is the same file list light-sync uses.
# After the update that lands this patch, the installed wrapper carries
# 126's restore block, and the NEXT update git-syncs cleanly instead of
# falling back to the tarball.
#
# FOLD NOTE (2026-12-05, patch consolidation): this patch's STEP is
# already folded into the committed install.sh (placement, "Patch 136"
# comment + repo-bins loop); the direct edit rides in the same commit
# as this patch file. This patch file carries the same edit at runtime,
# so a tree that somehow lacks the fold still gets it; on the folded
# tree it prints "already present, skipping" and changes nothing.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. The placement section runs after the
# patch phase, so the loop is present when placement runs. FORK_OUT is
# accepted but unused.
#
# Standalone: bash v2/patches/136-repo-bins-placement.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: git-marker-fix-work/sim-136.py replays this patch onto a
# pristine install.sh and onto the folded install.sh, and checks:
# bash -n clean, idempotent second run, the repo-bins loop inserted
# once after the FORK_OUT copy and before the marker write; and the
# loop itself run against mock dirs: a differing wrapper is copied
# atomically, an identical one is left alone, a missing repo file is
# skipped, and a missing bin dir is skipped.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "136-repo-bins-placement.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "136-repo-bins-placement.sh: $1" >&2; exit 1; }
CHANGED=0

# --- Placement: install the repo bins (patch 136) ---
step "Installing the repo bins during placement (patch 136)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 136 placement edit failed"; }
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
    _die("%s not in installer dir, cannot add the repo-bins placement step" % rel)

MARKER = "# Patch 136: install the repo bins (hexciri-update-hexciri and friends)"
if MARKER in s:
    print("repo-bins placement step: already present, skipping")
    sys.exit(0)

STEP = r'''# Patch 136: install the repo bins (hexciri-update-hexciri and friends)
# during placement, not just light-sync. The installed wrapper is the
# file that runs git_sync, and patch 126's restore fix edits the repo's
# v2/hexciri-update-hexciri. Placement only ever copied FORK_OUT/bin/,
# which never contains the repo wrapper (it is a repo file, not an
# upstream bin), so the installed wrapper never gained 126's fix and
# git sync kept failing on the dirty checkout. Copy the repo bins
# atomically (temp file in the bin dir + rename) so a running wrapper
# keeps reading the old inode. Only copies when the content differs.
for _rb in hexciri-update-hexciri hexciri-theme-ansi hexciri-theme-color hexciri-theme-link hexciri-web-search hexciri-settings-tabs hexciri-launch-settings hexciri-font-maple-cn-present; do
  if [ -f "$HEXCIRI_REPO_ROOT/v2/$_rb" ] && [ -d /usr/share/hexciri/bin ]; then
    if ! cmp -s "$HEXCIRI_REPO_ROOT/v2/$_rb" "/usr/share/hexciri/bin/$_rb" 2>/dev/null; then
      _rb_tmp="$(sudo mktemp /usr/share/hexciri/bin/.${_rb}.XXXXXX 2>/dev/null || echo "")"
      if [ -n "$_rb_tmp" ] && sudo cp -a "$HEXCIRI_REPO_ROOT/v2/$_rb" "$_rb_tmp" 2>/dev/null && sudo chmod 755 "$_rb_tmp" 2>/dev/null && sudo mv "$_rb_tmp" "/usr/share/hexciri/bin/$_rb" 2>/dev/null; then
        info "  repo bin updated: /usr/share/hexciri/bin/$_rb"
      else
        [ -n "$_rb_tmp" ] && sudo rm -f "$_rb_tmp" 2>/dev/null || true
        warn "  could not update /usr/share/hexciri/bin/$_rb"
      fi
      unset _rb_tmp
    fi
  fi
done
unset _rb
'''
anchor = (
    'sudo chmod +x "$HEXCIRI_PATH"/bin/* 2>/dev/null || true\n'
    '# Installer tree sha marker for hexciri-update-hexciri: it re-runs this\n'
)
if s.count(anchor) != 1:
    _die("placement anchor occurs %d times, want exactly 1 (bin chmod / marker comment)" % s.count(anchor))
s = s.replace(anchor, 'sudo chmod +x "$HEXCIRI_PATH"/bin/* 2>/dev/null || true\n' + STEP + '# Installer tree sha marker for hexciri-update-hexciri: it re-runs this\n', 1)

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.136.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, stat.S_IMODE(os.stat(path).st_mode))
    os.replace(tmp, path)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
print("patched: repo-bins placement step inserted")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched install.sh must still parse, placement step intact ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 136 edit"
grep -Fq '# Patch 136: install the repo bins (hexciri-update-hexciri and friends)' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 136 placement step"
[ "$(grep -Fc '# Patch 136: install the repo bins (hexciri-update-hexciri and friends)' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh patch 136 placement step occurs more than once"
grep -Fq 'for _rb in hexciri-update-hexciri hexciri-theme-ansi' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 136 repo-bins loop"
grep -Fq 'sudo mv "$_rb_tmp" "/usr/share/hexciri/bin/$_rb"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 136 atomic rename"

printf 'repo-bins-placement patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 136: repo bins now install during placement, so the installed wrapper gains patch 126's git_sync restore"
