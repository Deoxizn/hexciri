#!/usr/bin/env bash
# Hexciri fork patch 112: show the compact progress bar complete (100%)
# at the end of an update/re-run.
#
# The compact bar total (_HC_STEP_TOTAL) is the grep count of every
# `step "` call in v2/install.sh (66), but an update/re-run only runs
# about 51 of them: it skips the fresh-install-only steps and the reboot
# step. So the bar tops out at 51/66 = 77% and reads like a stall, even
# though the update completed fine (2026-12-03, Devi, dokoz log: first
# bar hits 100%, second bar stops around 75%). Devi: when the work is
# done and it moves to the next step, it is 100%.
#
# Fix: in hc_summary() -- the single choke point at the end of every
# run, fresh install and re-run, full and --re-apply -- force the bar to
# 100% before the summary prints. Set _HC_STEP_N to _HC_STEP_TOTAL and
# show the final bar line, then the summary's first blank line ends it.
# No-op when already at 100% (fresh install: nothing changes) and in
# verbose/non-TTY mode (_hc_show returns early there). No rework of the
# step counting or the total, just make the finished bar honest.
#
# Robustness (2026-12-04): patch 127 adds _pstated to the `local` line
# and the `_ptotal=0` line in hc_summary, so a contiguous anchor or
# already-present check spanning those lines can never match once 127
# has run (it only matched a pristine install.sh, which 112 never sees
# on a re-exec because 127 runs first in the same pass). Detection now
# checks for 112's own functional line only, and the anchor is a regex
# on the `local` line that tolerates extra variables on it. The 112
# block is inserted after the `local` line without re-stating the
# `local` or `_ptotal=0` lines, so their exact text never matters.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. FORK_OUT is accepted but unused.
#
# Standalone: bash v2/patches/112-progress-bar-complete.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: patch-112-work/sim.sh replays this patch onto a pristine
# install.sh and unit-tests the real hc_summary/_hc_show/step code
# from the patched file on a PTY (re-run final bar 100%, fresh
# install output byte-identical, verbose/non-TTY unchanged).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "112-progress-bar-complete.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "112-progress-bar-complete.sh: $1" >&2; exit 1; }
CHANGED=0

# --- Force the compact bar to 100% in hc_summary() ---
step "Showing the compact progress bar complete at the end of a run (patch 112)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 112 hc_summary edit failed"; }
import os
import re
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
    _die("%s not in installer dir, cannot patch hc_summary" % rel)

# Detection: 112's own functional line only. 127 adds _pstated to the
# `local` line and the `_ptotal=0` line, so a contiguous-block check
# spanning them breaks once 127 has run; this line is never touched
# by 127 (or any other patch), so it detects 112's presence alone.
MARKER = '_HC_STEP_N="$_HC_STEP_TOTAL"'
if MARKER in s:
    print("hc_summary complete-bar already present, skipping")
    sys.exit(0)

# Anchor: hc_summary() { + the `local` line, tolerating extra variables
# on it (127 adds _pstated). Insert the 112 block right after the
# `local` line; do not re-state the `local` or `_ptotal=0` lines, so
# their exact text never matters.
pat = re.compile(
    r"^hc_summary\(\) \{\n  local _ptotal _papplied _pskipped[^\n]*\n",
    re.MULTILINE,
)
matches = pat.findall(s)
if len(matches) != 1:
    _die("hc_summary anchor occurs %d times, want exactly 1" % len(matches))
m = pat.search(s)
block = (
    "  # Patch 112: the bar total counts every step in this file, but a re-run\n"
    "  # skips the fresh-install-only steps and the reboot step, so it only\n"
    "  # runs ~51 of 66 and the bar stops at 77%. The work is done; show the\n"
    "  # bar complete before the summary prints. No-op when already at 100%\n"
    "  # (fresh install) and in verbose/non-TTY mode (_hc_show returns early).\n"
    "  if [ \"${_HC_STEP_TOTAL:-0}\" -gt 0 ] && [ \"${_HC_STEP_N:-0}\" -lt \"$_HC_STEP_TOTAL\" ]; then\n"
    "    _HC_STEP_N=\"$_HC_STEP_TOTAL\"\n"
    "    _hc_show \"Done\"\n"
    "  fi\n"
)
s = s[:m.end()] + block + s[m.end():]
if s.count(MARKER) != 1:
    _die("hc_summary patched block occurs %d times after the edit, want exactly 1" % s.count(MARKER))

# Atomic write: temp file in the same directory + rename, so a running
# bash keeps reading the old inode (patch 105 re-execs the new copy).
# Preserve the original mode: install.sh is run via `bash install.sh`
# but its mode is part of the tree.
mode = stat.S_IMODE(os.stat(path).st_mode)
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.112.", suffix=".tmp")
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
print("patched: hc_summary complete-bar")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched install.sh must still parse, bar logic intact ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 112 edit"
grep -q '_hc_show "Done"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 112 _hc_show Done call"
[ "$(grep -c '_hc_show "Done"' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh _hc_show Done call occurs more than once"
grep -q '_HC_STEP_N="$_HC_STEP_TOTAL"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 112 step-count force"
grep -q '^hc_summary() {' "$INSTALLER_DIR/install.sh" || die "install.sh lost hc_summary"
grep -q '^_hc_show() {' "$INSTALLER_DIR/install.sh" || die "install.sh lost _hc_show"
grep -q '^step() {' "$INSTALLER_DIR/install.sh" || die "install.sh lost step()"

printf 'progress-bar-complete patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 112: compact progress bar forced to 100% in hc_summary (re-run no longer stops at 77%)"
