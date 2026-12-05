#!/usr/bin/env bash
# Hexciri fork patch 126: git_sync restores patch-time artifacts before pull.
#
# The bug (2026-12-03/04, Devi, dokoz): every `hexciri update` dirties
# the install checkout (~/.local/opt/hexciri-nyx) because patches rewrite
# v2/install.sh and v2/hexciri-tools.toml in the tree at install time.
# The next update's `git pull --ff-only` then refuses on the dirty tree
# ("cannot fast-forward; you have local changes") and falls back to the
# 43 MB tarball every time. The manual workaround is `git -C
# ~/.local/opt/hexciri-nyx checkout -- v2/install.sh
# v2/hexciri-tools.toml` before updating, which Devi ran on all three
# PCs on 2026-12-03 and again on 2026-12-04. The durable fix, approved
# by Devi 2026-12-04 ("we need to fix that issue ASAP otherwise this
# project just a ticking timebomb"), is to have git_sync restore those
# files itself before pulling, so a dirty checkout can never wedge git
# sync again.
#
# The fix: in git_sync(), after the fetch and before the branch
# checkout + pull, restore the three patch-time artifact files to HEAD
# when they are dirty: v2/install.sh, v2/hexciri-update-hexciri,
# v2/hexciri-tools.toml. These carry no user data; they are only ever
# modified by patch insertions at install time. The restore is atomic
# (git show to a temp file + rename), so a running bash keeps reading
# the old inode if the file being restored happens to be the wrapper
# itself, and the restored content takes effect on the next run. A
# restore failure only logs; git_sync continues to the pull, which may
# then fail and fall back to the tarball exactly as before, so the
# update never dies here. This does NOT cover the separate
# pizza.dirty.settings plugin checkout (a different repo dir); that one
# still needs a git restore in its own plugin dir.
#
# This patch edits v2/hexciri-update-hexciri itself (the wrapper).
# The wrapper is the file that invokes install.sh, so the edit takes
# effect on the NEXT update after this patch lands (the running wrapper
# is already in memory). The edit is written atomically (temp file in
# the same directory + rename, mode preserved) so a running bash keeps
# reading the old inode.
#
# Standalone: bash v2/patches/126-git-sync-restore.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: parked-items-work/sim-126.py replays this patch onto a pristine
# hexciri-update-hexciri and checks: bash -n clean, idempotent second
# run, the restore block inserted once at the right anchor; and the
# restore block itself run against mock git checkouts: a dirty
# install.sh + hexciri-tools.toml are restored and a pull then
# succeeds, a clean checkout is untouched, a restore failure logs and
# the pull still runs (tarball fallback path), and restoring the
# wrapper file itself while it is running does not disturb the running
# process (atomic rename keeps the old inode).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "126-git-sync-restore.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "126-git-sync-restore.sh: $1" >&2; exit 1; }
CHANGED=0

# --- git_sync: restore patch-time artifacts before pull (patch 126) ---
step "Making git_sync restore dirty patch-time artifacts before pull (patch 126)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 126 git_sync edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]
rel = "hexciri-update-hexciri"
path = os.path.join(install_dir, rel)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in installer dir, cannot patch git_sync" % rel)

MARKER = "# Patch 126: restore patch-time artifacts before pull"
if MARKER in s:
    print("git_sync restore block: already present, skipping")
    sys.exit(0)

anchor = (
    '    git_retry git -C "$CHECKOUT" fetch --quiet origin "$BRANCH" || { detail "git fetch failed"; return 1; }\n'
    '    git -C "$CHECKOUT" checkout --quiet "$BRANCH" 2>>"$DETAIL_LOG" || { detail "git checkout $BRANCH failed"; return 1; }\n'
)
if s.count(anchor) != 1:
    _die("git_sync anchor occurs %d times, want exactly 1 (fetch / branch checkout)" % s.count(anchor))

BLOCK = r'''    # Patch 126: restore patch-time artifacts before pull. Patches
    # rewrite v2/install.sh and v2/hexciri-tools.toml in the checkout at
    # install time, so the next update's `git pull --ff-only` refuses on
    # the dirty tree and falls back to the 43 MB tarball every time.
    # These three files carry no user data; restore them to HEAD when
    # dirty, before the branch checkout and pull. The restore is atomic
    # (git show to a temp file + rename) so a running bash keeps reading
    # the old inode if the file being restored is this wrapper itself.
    # A restore failure only logs; the pull may then fail and the
    # tarball fallback handles it, the update never dies here. Does NOT
    # cover the separate pizza.dirty.settings plugin checkout.
    for _rs in v2/install.sh v2/hexciri-update-hexciri v2/hexciri-tools.toml; do
      if git -C "$CHECKOUT" status --porcelain -- "$_rs" 2>>"$DETAIL_LOG" | grep -q .; then
        _rs_tmp="$(mktemp "$CHECKOUT/$_rs.XXXXXX" 2>/dev/null || echo "")"
        if [ -n "$_rs_tmp" ] && git -C "$CHECKOUT" show "HEAD:$_rs" > "$_rs_tmp" 2>>"$DETAIL_LOG"; then
          if mv "$_rs_tmp" "$CHECKOUT/$_rs" 2>>"$DETAIL_LOG"; then
            detail "git sync: restored dirty patch-time artifact $_rs"
          else
            rm -f "$_rs_tmp"
            detail "git sync: could not restore $_rs (mv failed), leaving it dirty"
          fi
        else
          [ -n "$_rs_tmp" ] && rm -f "$_rs_tmp"
          detail "git sync: could not restore $_rs (git show failed), leaving it dirty"
        fi
        unset _rs_tmp
      fi
    done
    unset _rs
'''
s = s.replace(anchor, '    git_retry git -C "$CHECKOUT" fetch --quiet origin "$BRANCH" || { detail "git fetch failed"; return 1; }\n' + BLOCK + '    git -C "$CHECKOUT" checkout --quiet "$BRANCH" 2>>"$DETAIL_LOG" || { detail "git checkout $BRANCH failed"; return 1; }\n', 1)

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".hexciri-update-hexciri.126.", suffix=".tmp")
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
print("patched: git_sync restore block inserted")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched wrapper must still parse, restore block intact ---
bash -n "$INSTALLER_DIR/hexciri-update-hexciri" || die "hexciri-update-hexciri fails bash -n after the patch 126 edit"
grep -Fq '# Patch 126: restore patch-time artifacts before pull' "$INSTALLER_DIR/hexciri-update-hexciri" || die "wrapper lost the patch 126 marker"
[ "$(grep -Fc '# Patch 126: restore patch-time artifacts before pull' "$INSTALLER_DIR/hexciri-update-hexciri")" = "1" ] || die "wrapper patch 126 marker occurs more than once"
grep -Fq 'for _rs in v2/install.sh v2/hexciri-update-hexciri v2/hexciri-tools.toml; do' "$INSTALLER_DIR/hexciri-update-hexciri" || die "wrapper lost the patch 126 restore loop"
grep -Fq 'git -C "$CHECKOUT" show "HEAD:$_rs" > "$_rs_tmp"' "$INSTALLER_DIR/hexciri-update-hexciri" || die "wrapper lost the patch 126 git show restore"
grep -q '^git_sync() {' "$INSTALLER_DIR/hexciri-update-hexciri" || die "wrapper lost git_sync"

printf 'git-sync-restore patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 126: git_sync now restores dirty patch-time artifacts before pull (no more tarball fallback on a dirty checkout)"
