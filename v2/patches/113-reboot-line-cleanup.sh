#!/usr/bin/env bash
# Hexciri fork patch 113: drop the parenthetical from the re-run reboot
# line in the update summary.
#
# hc_summary() sets the re-run reboot value to
# "no (the update handles the reboot offer)", so the summary prints
# "Reboot needed: no (the update handles the reboot offer)". The aside
# is noise (2026-12-03, Devi, dokoz log): the update's reboot offer is
# a separate step, and the fresh-install value is a bare "yes", so the
# re-run value should be a bare "no". The log path the summary prints
# ("Full log: ...") already covers where to look.
#
# Fix: in hc_summary(), set _reboot to "no" for a re-run. The
# fresh-install "yes" is unchanged, and so is the separate info line
# later in install.sh that mentions the reboot offer in prose.
#
# Robustness (2026-12-04): detection now checks for 113's own
# functional line (`_reboot="no"`) instead of the whole contiguous
# block, so a future patch that touches the surrounding lines cannot
# break the already-present check the way 127's hc_summary edit
# broke 112's. The anchor is unchanged (127 never touches the
# reboot lines), and the edit is identical.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. FORK_OUT is accepted but unused.
#
# Standalone: bash v2/patches/113-reboot-line-cleanup.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: patch-113-work/sim.py replays this patch onto a pristine
# install.sh and unit-tests the real hc_summary code from the patched
# file on a PTY (re-run summary "Reboot needed: no", fresh-install
# summary byte-identical, verbose/non-TTY unchanged). It also checks
# the directly edited wrapper v2/hexciri-update-hexciri has no
# "(re-apply: ...)", "(light sync, ...)" or "(details: ...)" aside
# left on its user-facing echo lines.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "113-reboot-line-cleanup.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "113-reboot-line-cleanup.sh: $1" >&2; exit 1; }
CHANGED=0

# --- Bare "no" for the re-run reboot value in hc_summary() ---
step "Dropping the parenthetical from the re-run reboot line (patch 113)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 113 hc_summary edit failed"; }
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
    _die("%s not in installer dir, cannot patch hc_summary" % rel)

anchor = (
    "  if [ \"${IS_RERUN:-0}\" = \"1\" ]; then\n"
    "    _title=\"Hexciri update complete.\"\n"
    "    _reboot=\"no (the update handles the reboot offer)\"\n"
)
new = (
    "  if [ \"${IS_RERUN:-0}\" = \"1\" ]; then\n"
    "    _title=\"Hexciri update complete.\"\n"
    "    # Patch 113: the parenthetical is noise on the summary line;\n"
    "    # the update's reboot offer is a separate step, not this value.\n"
    "    _reboot=\"no\"\n"
)

if '_reboot="no"' in s:
    print("hc_summary bare-no already present, skipping")
    sys.exit(0)
if s.count(anchor) != 1:
    _die("hc_summary anchor occurs %d times, want exactly 1" % s.count(anchor))
s = s.replace(anchor, new, 1)
if s.count(new) != 1:
    _die("hc_summary patched block occurs %d times after the edit, want exactly 1" % s.count(new))

# Atomic write: temp file in the same directory + rename, so a running
# bash keeps reading the old inode (patch 105 re-execs the new copy).
# Preserve the original mode: install.sh is run via `bash install.sh`
# but its mode is part of the tree.
mode = stat.S_IMODE(os.stat(path).st_mode)
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.113.", suffix=".tmp")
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
print("patched: hc_summary bare-no")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched install.sh must still parse, summary intact ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 113 edit"
grep -q '_reboot="no"$' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 113 bare-no reboot value"
[ "$(grep -c '_reboot="no"$' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh bare-no reboot value occurs more than once"
grep -q '_reboot="yes"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the fresh-install reboot yes"
[ "$(grep -c 'the update handles the reboot offer' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh reboot-offer phrase count changed (want only the prose info line left)"
grep -q '^hc_summary() {' "$INSTALLER_DIR/install.sh" || die "install.sh lost hc_summary"
grep -q "Reboot needed: %s" "$INSTALLER_DIR/install.sh" || die "install.sh lost the Reboot needed summary line"

printf 'reboot-line-cleanup patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 113: re-run summary reboot line is a bare no (parenthetical dropped)"

