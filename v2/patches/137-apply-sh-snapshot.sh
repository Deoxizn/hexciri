#!/usr/bin/env bash
# Hexciri fork patch 137: snapshot apply.sh for the installer marker.
#
# Root cause (2026-12-04, Devi, dokoz): the "installer did not finish
# updating" ERROR still fires at the end of a successful update, even
# though patch 114 was supposed to fix the marker mismatch and patch
# 128 folded it into install.sh. Patch 114/128 only snapshot install.sh.
# But installer_tree_sha() also hashes every file in v2/patches/,
# including apply.sh, and patch 127 REWRITES apply.sh during the patch
# phase (it adds the per-patch skip path). The wrapper computes NEW_SHA
# over the SYNCED tree (original apply.sh); install.sh writes the marker
# over the POST-PATCH tree (modified apply.sh). The install.sh component
# is fixed by the snapshot, but apply.sh has no snapshot, so the marker
# can never equal NEW_SHA once 127 lands. The error fires on every
# update, even though the update completed.
#
# The fix, same pattern as 114/128: snapshot apply.sh before the patch
# phase (exported, set-only-when-unset, so the patch-105 re-exec
# inherits the ORIGINAL pre-patch sha), and have installer_tree_sha()
# use the snapshot for the apply.sh component when set. The marker then
# reflects the SYNCED tree on both sides. This patch carries the same
# two edits at runtime, so a tree that somehow lacks the fold still
# gets them; on the folded tree it prints "already present, skipping"
# and changes nothing. The fold (direct edit to install.sh) rides in
# the same commit as this patch file, because the snapshot must exist
# in the FIRST process: a runtime patch runs during the patch phase,
# after the snapshot point, so it alone cannot capture the synced
# apply.sh hash.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. FORK_OUT is accepted but unused.
#
# Standalone: bash v2/patches/137-apply-sh-snapshot.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: git-marker-fix-work/sim-137.py replays this patch onto a
# pristine install.sh and onto the folded install.sh, and simulates
# the marker cycle: with patch 127 applied to apply.sh and no
# snapshot, marker != NEW_SHA (bug reproduced); with the snapshot,
# marker == NEW_SHA (fix verified). Also checks bash -n, idempotent
# second run, and the light-sync / fork-cache-hit fallback (no
# snapshot) still hashes the live file.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "137-apply-sh-snapshot.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "137-apply-sh-snapshot.sh: $1" >&2; exit 1; }
CHANGED=0

# --- Marker reflects the SYNCED tree for apply.sh too (two edits) ---
step "Making the installer marker reflect the synced apply.sh (patch 137)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 137 marker edit failed"; }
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

# Edit 1: installer_tree_sha() uses the pre-patch snapshot for apply.sh.
anchor1 = (
    '    if [ -d "$INSTALLER_DIR/patches" ]; then\n'
    '      for _ts in "$INSTALLER_DIR"/patches/*; do\n'
    '        [ -f "$_ts" ] && sha256sum "$_ts"\n'
    '      done\n'
)
new1 = (
    '    if [ -d "$INSTALLER_DIR/patches" ]; then\n'
    '      for _ts in "$INSTALLER_DIR"/patches/*; do\n'
    '        # Patch 137: apply.sh is rewritten by patch 127 during the\n'
    '        # patch phase, so hash the pre-patch snapshot when set (like\n'
    '        # install.sh above), or the marker can never equal the\n'
    '        # wrapper\'s NEW_SHA (which hashed the synced apply.sh).\n'
    '        if [ -f "$_ts" ]; then\n'
    '          if [ "$_ts" = "$INSTALLER_DIR/patches/apply.sh" ] && [ -n "${_APPLY_SH_SHA_BEFORE_PATCHES:-}" ]; then\n'
    '            printf \'%s  %s\\n\' "$_APPLY_SH_SHA_BEFORE_PATCHES" "$_ts"\n'
    '          else\n'
    '            sha256sum "$_ts"\n'
    '          fi\n'
    '        fi\n'
    '      done\n'
)

# Edit 2: snapshot apply.sh before the patch phase, exported + preserved.
anchor2 = (
    'if [ -z "${_INSTALL_SH_SHA_BEFORE_PATCHES:-}" ]; then\n'
    '  _INSTALL_SH_SHA_BEFORE_PATCHES="$(sha256sum "$INSTALLER_DIR/install.sh" 2>/dev/null | cut -d\' \' -f1)"\n'
    '  export _INSTALL_SH_SHA_BEFORE_PATCHES\n'
    'fi\n'
)
new2 = (
    'if [ -z "${_INSTALL_SH_SHA_BEFORE_PATCHES:-}" ]; then\n'
    '  _INSTALL_SH_SHA_BEFORE_PATCHES="$(sha256sum "$INSTALLER_DIR/install.sh" 2>/dev/null | cut -d\' \' -f1)"\n'
    '  export _INSTALL_SH_SHA_BEFORE_PATCHES\n'
    'fi\n'
    '# Patch 137: snapshot apply.sh too. Patch 127 rewrites it during the\n'
    '# patch phase, and installer_tree_sha() hashes it, so without a\n'
    '# pre-patch snapshot the marker can never equal the wrapper\'s NEW_SHA\n'
    '# (which hashed the synced apply.sh). Same export + set-only-when-unset\n'
    '# pattern as install.sh above, so the patch-105 re-exec inherits the\n'
    '# ORIGINAL pre-patch sha.\n'
    'if [ -z "${_APPLY_SH_SHA_BEFORE_PATCHES:-}" ]; then\n'
    '  _APPLY_SH_SHA_BEFORE_PATCHES="$(sha256sum "$INSTALLER_DIR/patches/apply.sh" 2>/dev/null | cut -d\' \' -f1)"\n'
    '  export _APPLY_SH_SHA_BEFORE_PATCHES\n'
    'fi\n'
)

edits = 0
if new1 in s:
    print("installer_tree_sha apply.sh snapshot already present, skipping")
else:
    if s.count(anchor1) != 1:
        _die("installer_tree_sha patches-loop anchor occurs %d times, want exactly 1" % s.count(anchor1))
    s = s.replace(anchor1, new1, 1)
    if s.count(new1) != 1:
        _die("installer_tree_sha patched block occurs %d times after the edit, want exactly 1" % s.count(new1))
    print("patched: installer_tree_sha apply.sh snapshot")
    edits += 1

if new2 in s:
    print("apply.sh snapshot export/preserve already present, skipping")
else:
    if s.count(anchor2) != 1:
        _die("apply.sh snapshot anchor occurs %d times, want exactly 1" % s.count(anchor2))
    s = s.replace(anchor2, new2, 1)
    if s.count(new2) != 1:
        _die("apply.sh snapshot patched block occurs %d times after the edit, want exactly 1" % s.count(new2))
    print("patched: apply.sh snapshot export/preserve")
    edits += 1

if edits == 0:
    sys.exit(0)

# Atomic write: temp file in the same directory + rename, mode preserved.
mode = stat.S_IMODE(os.stat(path).st_mode)
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.137.", suffix=".tmp")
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
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 137 edit"
grep -Fq 'printf '\''%s  %s\n'\'' "$_APPLY_SH_SHA_BEFORE_PATCHES" "$_ts"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 137 apply.sh snapshot printf line"
[ "$(grep -Fc 'printf '\''%s  %s\n'\'' "$_APPLY_SH_SHA_BEFORE_PATCHES" "$_ts"' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh apply.sh snapshot printf line occurs more than once"
grep -Fq 'export _APPLY_SH_SHA_BEFORE_PATCHES' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 137 apply.sh snapshot export"
[ "$(grep -Fc 'export _APPLY_SH_SHA_BEFORE_PATCHES' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh apply.sh snapshot export occurs more than once"
grep -Fq 'if [ -z "${_APPLY_SH_SHA_BEFORE_PATCHES:-}" ]; then' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 137 apply.sh snapshot preserve guard"
grep -q '^installer_tree_sha() {' "$INSTALLER_DIR/install.sh" || die "install.sh lost installer_tree_sha"
grep -Fq 'export _INSTALL_SH_SHA_BEFORE_PATCHES' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 114/128 install.sh snapshot export"

printf 'apply-sh-snapshot patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 137: installer marker now reflects the synced apply.sh too, no more fall-through or ERROR when patch 127 rewrites it"
