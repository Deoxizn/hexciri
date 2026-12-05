#!/usr/bin/env bash
# Hexciri fork patch 139: a fork-cache miss must reset the per-patch
# skip to a full replay.
#
# The bug (2026-12-04, Kitten's PC, brtykttn@daddys-g1sniperz87):
# the update to d214db4 aborted at placement with "binds chain broken
# in fork (Super+Space apps / Super+Alt+Space menu would not register)".
# The fork log showed every patch skipped ("skipped (unchanged,
# per-patch state)") on a fork that had just been built fresh from the
# upstream tarball, so the binds swap from patch 01 never landed and
# the placement guard rightly refused the fork.
#
# The chain: _patch_skip_decide (patch 127) runs BEFORE the fork-cache
# branches and sets incremental mode + a skip file whenever the state
# file matches and the cached patched fork exists. But the cache check
# can then independently decide MISS (upstream fingerprint changed,
# upstream cache deleted, any other reason), and the installer
# full-forks a fresh upstream tree into FORK_OUT. Nothing on that
# path reset _PATCH_SKIP_MODE / _PATCH_SKIP_FILE back to full, so
# apply.sh skipped all unchanged patches onto a PRISTINE tree. The
# skip file is only valid when FORK_OUT is the cached PATCHED fork
# (patch 127 Edit C); on a fresh tree it must be void.
#
# The miss itself was caused by patch 127's Edit I (removed in the
# same update as this patch): it replaced the patch-guard comment at
# install.sh:2460, which lies INSIDE upstream_fingerprint()'s sed
# range, so the fingerprint differed between the pristine install.sh
# (phase 1, after git_sync restore) and the 127-patched install.sh
# (phase 2, re-exec), and the cache missed on every re-exec'd run.
# Removing Edit I stops the thrash; this patch is the safety net that
# makes a skip-on-a-fresh-tree impossible for ANY miss reason, not
# just that one. (Patch 127 Edit D already resets the mode when the
# incremental tree fails its bootstrap check; this covers the plain
# miss, where Edit D never fires because SKIP_UPSTREAM is 0.)
#
# General fix, no monitor, hardware, or machine-specific content.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# The edit is written atomically (temp file + rename), so the running
# bash keeps reading the old inode, and patch 105's re-exec then runs
# the patched copy once. The edit sits in the upstream-cache miss
# branch, OUTSIDE upstream_fingerprint()'s sed range (Fork and rename
# .. Apply fork patches), so it does not change the fingerprint.
# Idempotent: re-running on an already-patched tree prints "already
# present, skipping" and changes nothing.
#
# Standalone: bash v2/patches/139-skip-reset-on-cache-miss.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#
# Sim: binds-skip-fix-work/sim.py replays this patch onto a pristine
# install.sh and onto a 127-patched install.sh and checks: bash -n
# clean, idempotent second run, the reset lands once in the miss
# branch and nowhere else, the upstream fingerprint range hash is
# unchanged by it, and a harness executing the real _patch_skip_decide
# + fork-cache-check code proves the bug (incremental + miss leaves
# the skip file set, so apply.sh would skip everything on a fresh
# tree) and the fix (the miss resets mode to full and clears the
# skip file), while the incremental-hit path still keeps its skip file.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "139-skip-reset-on-cache-miss.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "139-skip-reset-on-cache-miss.sh: $1" >&2; exit 1; }
CHANGED=0

step "Resetting the per-patch skip on a fork-cache miss (patch 139)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 139 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot reset the per-patch skip on a cache miss" % rel)


def _once(s, marker, anchor, replacement, what):
    """Insert replacement at anchor (count must be exactly 1), unless
    marker is already present (idempotent re-run). Returns new s.
    Records whether anything changed, so the final line reports it
    truthfully (unlike the 127 template, which prints "patched:"
    unconditionally and makes the shell case always say changed)."""
    if marker in s:
        print("%s: already present, skipping" % what)
        return s
    if s.count(anchor) != 1:
        _die("%s: anchor not found exactly once (count %d)" % (what, s.count(anchor)))
    _changed.append(what)
    return s.replace(anchor, replacement, 1)


_changed = []


# The upstream-cache miss branch: FORK_OUT is about to be a fresh
# upstream tree, never the cached patched fork, so the skip file
# _patch_skip_decide built is void here. Reset to a full replay.
# Anchor is the miss info line (exactly once in install.sh); the
# branch sits before the "Fork and rename" section, OUTSIDE
# upstream_fingerprint()'s sed range, so this edit never moves it.
s = _once(
    s,
    "# Per-patch skip state (patch 139): cache miss resets the skip",
    '  info "Fork cache miss (upstream): forking Omarchy $PINNED_SHA (full fork; per-file detail: $FORK_LOG)"\n',
    '  info "Fork cache miss (upstream): forking Omarchy $PINNED_SHA (full fork; per-file detail: $FORK_LOG)"\n'
    '  # Per-patch skip state (patch 139): cache miss resets the skip.\n'
    '  # _patch_skip_decide runs before the cache branches and may have\n'
    '  # set incremental mode + a skip file, but that file is only valid\n'
    '  # when FORK_OUT is the cached PATCHED fork (patch 127 Edit C). A\n'
    '  # miss means FORK_OUT is a fresh upstream tree, so skipping the\n'
    '  # unchanged patches would ship an unpatched fork (Kitten\'s PC\n'
    '  # 2026-12-04: all patches skipped on a fresh tree, binds swap\n'
    '  # lost, placement guard refused the fork). Reset to full replay.\n'
    '  _PATCH_SKIP_MODE="full"\n'
    '  _PATCH_SKIP_FILE=""\n',
    "install.sh skip reset on cache miss",
)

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

print("patched: install.sh skip reset on cache miss (patch 139)" if _changed
      else "install.sh skip reset on cache miss: already present, skipping")
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
printf '%s\n' "$_PY_TEXT" >>"$_patch_log" 2>/dev/null || true
rm -f "$_PY_OUT"
[ "$_PY_RC" = "0" ] || die "patch 139 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
  *already\ present*) CHANGED=0 ;;
esac

if [ "$CHANGED" = "1" ]; then
  info "  skip reset: a fork-cache miss now resets the per-patch skip to a full replay (patch 139)"
else
  info "  skip reset: install.sh already resets the per-patch skip on a cache miss, skipping"
fi
