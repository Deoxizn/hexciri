#!/usr/bin/env bash
# Hexciri fork patch 130: run lpmd.sh at install time (fresh-install gap).
#
# The gap (2026-12-04, Devi): install/hardware/intel/lpmd.sh is never
# run by the fork installer on fresh installs, so the intel-lpmd daemon
# only arrives on the first hexciri update. Patch 90 names the cause:
# copy_subsets copies install/helpers only, never install/hardware, and
# bin/omarchy-apply-hardware (which runs install/hardware/all.sh,
# including lpmd.sh) is NOT in is_allowed_bin, so the fork installer
# never copies lpmd.sh and never runs it. Patch 90 stages lpmd.sh into
# FORK_OUT/install/hardware/ from an embedded copy (so placement copies
# it to /usr/share/hexciri/install/hardware/) and runs a migration
# convergence step at patch time, which installs the daemon on an
# existing 181/213 laptop. Patch 94 adds a placement-step block that
# installs and enables the daemon on model 170 (Meteor Lake). But on a
# fresh install nothing invokes lpmd.sh itself: the patch-time
# migration runs in the install environment before the system is fully
# provisioned, and no install-time step runs the staged script, so a
# new Intel laptop still needs the first hexciri update to get the
# daemon.
#
# The fix: invoke the staged lpmd.sh from install.sh's placement step,
# right before patch 94's Meteor Lake block (so the daemon is installed
# before 94 configures its drop-in). The placement step runs on fresh
# installs and on every update, including --re-apply, and by this point
# the fork is placed, so the script exists at
# $HEXCIRI_PATH/install/hardware/intel/lpmd.sh and the bins it needs
# (hexciri-hw-intel, hexciri-battery-present, hexciri-pkg-add) are on
# PATH (/usr/share/hexciri/bin, exported earlier in install.sh).
# lpmd.sh itself gates on Intel + battery + a supported CPU model
# (151/154/170/172/181/183/186/189/191/204/213), installs intel-lpmd
# and enables the service; on any other machine it exits 0 silently.
# A failure only warns, it never aborts the install or update.
# This does not replace patch 94's block (model-170 drop-in) or patch
# 90's migration (existing 181/213 laptops); it is the install-time
# invocation both were waiting on.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. FORK_OUT is accepted but unused.
#
# Standalone: bash v2/patches/130-lpmd-fresh-install.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: parked-items-work/sim-130.py replays this patch onto the live
# install.sh and checks: bash -n clean, idempotent second run, the
# block inserted once in the placement step (before patch 94's block,
# inside the fork + placement guard); and the block itself run against
# mock homes with a fake lpmd.sh: it runs the staged script when
# present, warns and continues when the script is missing, warns and
# continues when the script fails, and does not run it twice.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "130-lpmd-fresh-install.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "130-lpmd-fresh-install.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: run lpmd.sh at install time (patch 130) ---
step "Adding the lpmd.sh install-time invocation to install.sh (patch 130)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 130 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot add the lpmd.sh invocation" % rel)

MARKER = "# Patch 130: run lpmd.sh at install time (fresh-install gap)"
if MARKER in s:
    print("install.sh lpmd.sh invocation: already present, skipping")
    sys.exit(0)

STEP = r'''# Patch 130: run lpmd.sh at install time (fresh-install gap).
# install/hardware/intel/lpmd.sh is never run by the fork installer on
# fresh installs (copy_subsets never copies install/hardware, and
# bin/omarchy-apply-hardware is not in is_allowed_bin), so the
# intel-lpmd daemon only arrives on the first hexciri update. Patch 90
# stages lpmd.sh into FORK_OUT/install/hardware/ and placement copies
# it to $HEXCIRI_PATH/install/hardware/, but nothing invokes it. Run it
# here, in the placement step, right before patch 94's Meteor Lake
# block (so the daemon is installed before 94 configures its drop-in).
# The placement step runs on fresh installs and on every update,
# including --re-apply. lpmd.sh gates itself on Intel + battery + a
# supported CPU model and installs + enables the daemon; on any other
# machine it exits 0. A failure only warns, it never aborts the
# install or update.
step "Running intel-lpmd setup (patch 130, lpmd.sh)"
if [ -x "$HEXCIRI_PATH/install/hardware/intel/lpmd.sh" ]; then
  if bash "$HEXCIRI_PATH/install/hardware/intel/lpmd.sh"; then
    info "intel-lpmd setup ran (lpmd.sh; installs + enables the daemon on supported Intel laptops)"
  else
    warn "lpmd.sh failed, intel-lpmd may not be installed (run by hand: bash /usr/share/hexciri/install/hardware/intel/lpmd.sh)"
  fi
else
  warn "lpmd.sh not found at $HEXCIRI_PATH/install/hardware/intel/lpmd.sh (patch 90 stages it; intel-lpmd setup skipped)"
fi

'''

anchor = 'step "Placing intel-lpmd Meteor Lake config (patch 94)"\n'
if s.count(anchor) != 1:
    _die("anchor not found exactly once in %s (count %d): patch 94 Meteor Lake step" % (rel, s.count(anchor)))
s = s.replace(anchor, STEP + anchor, 1)

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.130.", suffix=".tmp")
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
print("patched: lpmd.sh invocation inserted")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched install.sh must still parse, step intact ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 130 edit"
grep -Fq '# Patch 130: run lpmd.sh at install time (fresh-install gap)' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 130 marker"
[ "$(grep -Fc '# Patch 130: run lpmd.sh at install time (fresh-install gap)' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh patch 130 marker occurs more than once"
grep -Fq 'bash "$HEXCIRI_PATH/install/hardware/intel/lpmd.sh"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 130 lpmd.sh invocation"
grep -Fq 'step "Placing intel-lpmd Meteor Lake config (patch 94)"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 94 step"

printf 'lpmd-fresh-install patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 130: lpmd.sh now runs at install time (fresh installs get intel-lpmd)"
