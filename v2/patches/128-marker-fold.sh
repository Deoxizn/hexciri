#!/usr/bin/env bash
# Hexciri fork patch 127: fold patch 114 into install.sh, the marker fix.
#
# Root cause (2026-12-04, Devi, dokoz): the "installer did not finish
# updating" ERROR still fires at the end of a successful update (seen at
# 5ccc1f6), even though patch 114 was supposed to fix the marker
# mismatch. Patch 114 cannot work as a runtime patch. The first process
# runs the PRISTINE install.sh, whose patch-105 snapshot line (line
# 2454) is a plain assignment: it sets _INSTALL_SH_SHA_BEFORE_PATCHES
# to the synced (pre-patch) sha but does NOT export it. Patches then
# edit install.sh in the tree, including patch 114 itself, which adds
# the snapshot-export code to the FILE. The re-exec (line 2480) runs
# `exec env HEXCIRI_INSTALL_REEXECED=1 bash ...`, which does not pass
# the snapshot variable, so the second process never inherits it. The
# patched snapshot code then finds the variable unset and re-snapshots
# the ALREADY-PATCHED install.sh, so installer_tree_sha() returns the
# post-patch sha and the marker can never equal the wrapper's NEW_SHA
# (synced tree) whenever a patch touches install.sh. The fix must be in
# the COMMITTED install.sh itself, so the first process already exports
# the snapshot.
#
# This patch folds patch 114's two edits into the committed install.sh
# (the direct edit rides in the same commit as this patch file):
#   1. installer_tree_sha() uses _INSTALL_SH_SHA_BEFORE_PATCHES for the
#      install.sh component when set, so the marker reflects the SYNCED
#      tree.
#   2. The snapshot line exports the variable and only sets it when
#      unset, so the patch-105 re-exec inherits the ORIGINAL pre-patch
#      sha.
# This patch file carries the same two edits at runtime, so a tree that
# somehow lacks the fold still gets them; on the folded tree it prints
# "already present, skipping" and changes nothing. Patch 114 is removed
# from the MANIFEST (folded, superseded by this patch). The inserted
# comment text still says "Patch 114" because that is the fix's origin
# and the fold text must stay byte-identical for the already-present
# check.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. FORK_OUT is accepted but unused.
#
# Standalone: bash v2/patches/128-marker-fold.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: parked-items-work/sim-128.py replays this patch onto a pristine
# install.sh and onto the folded install.sh, and simulates the marker
# cycle: with the old (non-exported) snapshot line the re-exec loses
# the pre-patch sha and marker != NEW_SHA (bug reproduced); with the
# folded (exported) snapshot line the re-exec inherits it and marker ==
# NEW_SHA (fix verified). Also checks bash -n, idempotent second run,
# and the light-sync / fork-cache-hit fallback (no snapshot) still
# hashes the live file.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "128-marker-fold.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "128-marker-fold.sh: $1" >&2; exit 1; }
CHANGED=0

# --- Marker reflects the SYNCED tree (two edits in install.sh) ---
step "Making the installer marker reflect the synced tree, not the post-patch tree (patch 128)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 128 marker edit failed"; }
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
    _die("%s not in installer dir, cannot patch installer_tree_sha" % rel)

# Edit 1: installer_tree_sha() uses the pre-patch snapshot for install.sh.
anchor1 = (
    "installer_tree_sha() {\n"
    "  {\n"
    "    sha256sum \"$INSTALLER_DIR/install.sh\" 2>/dev/null || printf 'missing %s\\n' \"$INSTALLER_DIR/install.sh\"\n"
)
new1 = (
    "installer_tree_sha() {\n"
    "  {\n"
    "    # Patch 114: the marker must reflect the SYNCED tree (what the\n"
    "    # wrapper compared against), not the post-patch tree. Patches\n"
    "    # rewrite install.sh in the tree, so hashing the live file here\n"
    "    # makes the marker differ from the wrapper's NEW_SHA whenever a\n"
    "    # patch touches install.sh, and the wrapper falls through to a\n"
    "    # full re-run and prints ERROR even though the update completed.\n"
    "    # Use the pre-patch snapshot when set (exported at the snapshot\n"
    "    # below so the patch-105 re-exec inherits the ORIGINAL sha).\n"
    "    # The printf line matches sha256sum's \"<hash>  <path>\" output\n"
    "    # exactly, so the outer hash equals the wrapper's. Falls back to\n"
    "    # hashing the live file when no snapshot exists (light-sync and\n"
    "    # fork-cache-hit runs never reach the snapshot, and no patch ran\n"
    "    # there so live == synced).\n"
    "    if [ -n \"${_INSTALL_SH_SHA_BEFORE_PATCHES:-}\" ]; then\n"
    "      printf '%s  %s\\n' \"$_INSTALL_SH_SHA_BEFORE_PATCHES\" \"$INSTALLER_DIR/install.sh\"\n"
    "    else\n"
    "      sha256sum \"$INSTALLER_DIR/install.sh\" 2>/dev/null || printf 'missing %s\\n' \"$INSTALLER_DIR/install.sh\"\n"
    "    fi\n"
)

# Edit 2: snapshot is exported and preserved across the patch-105 re-exec.
anchor2 = (
    "# Patch 105: snapshot install.sh before the patch phase, so the re-exec\n"
    "# below only fires when a patch actually changed this file.\n"
    "_INSTALL_SH_SHA_BEFORE_PATCHES=\"$(sha256sum \"$INSTALLER_DIR/install.sh\" 2>/dev/null | cut -d' ' -f1)\"\n"
)
new2 = (
    "# Patch 105: snapshot install.sh before the patch phase, so the re-exec\n"
    "# below only fires when a patch actually changed this file.\n"
    "# Patch 114: export it and only set it when unset, so the patch-105\n"
    "# re-exec inherits the ORIGINAL pre-patch sha. installer_tree_sha()\n"
    "# uses it for the marker, so the marker reflects the SYNCED tree (what\n"
    "# the wrapper compared against). Without this, a patch that touches\n"
    "# install.sh makes the marker differ from the wrapper's NEW_SHA and the\n"
    "# wrapper falls through to a full re-run and prints ERROR even though\n"
    "# the update completed. The re-exec guard (HEXCIRI_INSTALL_REEXECED)\n"
    "# still blocks a second re-exec; the snapshot comparison below is\n"
    "# short-circuited there, so reusing the snapshot is harmless.\n"
    "if [ -z \"${_INSTALL_SH_SHA_BEFORE_PATCHES:-}\" ]; then\n"
    "  _INSTALL_SH_SHA_BEFORE_PATCHES=\"$(sha256sum \"$INSTALLER_DIR/install.sh\" 2>/dev/null | cut -d' ' -f1)\"\n"
    "  export _INSTALL_SH_SHA_BEFORE_PATCHES\n"
    "fi\n"
)

edits = 0
if new1 in s:
    print("installer_tree_sha pre-patch snapshot already present, skipping")
else:
    if s.count(anchor1) != 1:
        _die("installer_tree_sha anchor occurs %d times, want exactly 1" % s.count(anchor1))
    s = s.replace(anchor1, new1, 1)
    if s.count(new1) != 1:
        _die("installer_tree_sha patched block occurs %d times after the edit, want exactly 1" % s.count(new1))
    print("patched: installer_tree_sha pre-patch snapshot")
    edits += 1

if new2 in s:
    print("snapshot export/preserve already present, skipping")
else:
    if s.count(anchor2) != 1:
        _die("snapshot anchor occurs %d times, want exactly 1" % s.count(anchor2))
    s = s.replace(anchor2, new2, 1)
    if s.count(new2) != 1:
        _die("snapshot patched block occurs %d times after the edit, want exactly 1" % s.count(new2))
    print("patched: snapshot export/preserve")
    edits += 1

if edits == 0:
    sys.exit(0)

# Atomic write: temp file in the same directory + rename, so a running
# bash keeps reading the old inode (patch 105 re-execs the new copy).
# Preserve the original mode: install.sh is run via `bash install.sh`
# but its mode is part of the tree.
mode = stat.S_IMODE(os.stat(path).st_mode)
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.114.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, mode)
    os.replace(tmp, path)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched install.sh must still parse, marker logic intact ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 128 edit"
grep -Fq 'printf '\''%s  %s\n'\'' "$_INSTALL_SH_SHA_BEFORE_PATCHES" "$INSTALLER_DIR/install.sh"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 128 snapshot printf line"
[ "$(grep -Fc 'printf '\''%s  %s\n'\'' "$_INSTALL_SH_SHA_BEFORE_PATCHES" "$INSTALLER_DIR/install.sh"' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh snapshot printf line occurs more than once"
grep -Fq 'export _INSTALL_SH_SHA_BEFORE_PATCHES' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 128 snapshot export"
[ "$(grep -Fc 'export _INSTALL_SH_SHA_BEFORE_PATCHES' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh snapshot export occurs more than once"
grep -Fq 'if [ -z "${_INSTALL_SH_SHA_BEFORE_PATCHES:-}" ]; then' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 128 snapshot preserve guard"
grep -q '^installer_tree_sha() {' "$INSTALLER_DIR/install.sh" || die "install.sh lost installer_tree_sha"
grep -Fq '_INSTALL_SH_SHA_BEFORE_PATCHES="$(sha256sum' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 105 snapshot assignment"
grep -q 'HEXCIRI_INSTALL_REEXECED' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 105 re-exec guard"

printf 'marker-mismatch patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 114: installer marker now reflects the synced tree (pre-patch install.sh sha), no more fall-through or ERROR when a patch touches install.sh"
