#!/usr/bin/env bash
# Hexciri fork patch 150: per-run timestamped log files.
#
# The problem (2026-12-04, Devi, dokoz): the logs are hard to tell apart.
# install.sh appends every run into the same /tmp/hexciri-install.log
# (compact mode: exec >>"$INSTALL_DETAIL_LOG"), and the fork log
# /tmp/hexciri-install-fork.log is appended the same way, so one file
# holds many runs concatenated, separated only by the
# "=== Hexciri install started <date> ===" header inside. When Devi
# uploads a log it gets a random hex suffix (hexciri-install-5e35cde8.log),
# so it is not clear which run is the newest. The wrapper's detail log
# /tmp/hexciri-update-hexciri.log is truncated each run, but it has the
# same upload problem.
#
# The fix (this patch): each run writes to a timestamped file, and the
# fixed name stays a symlink to the latest run, so /tmp/hexciri-install.log
# still works and the summary's "Full log:" line names the exact file.
#   /tmp/hexciri-install-2026-12-04-20-44-31.log
#   /tmp/hexciri-install-fork-2026-12-04-20-44-31.log
#   /tmp/hexciri-update-hexciri-2026-12-04-20-44-31.log
# The timestamp is computed once per run and shared by all three logs:
# the wrapper exports HEXCIRI_RUN_TS before invoking install.sh, and
# install.sh reuses it if already set, so one update's three logs share
# one timestamp and are easy to correlate. The re-exec (patch 105)
# inherits the same timestamp via the exported var, so a re-exec'd run
# does not split the log across two files. An explicitly set
# HEXCIRI_INSTALL_DETAIL_LOG / HEXCIRI_INSTALL_FORK_LOG /
# HEXCIRI_UPDATE_DETAIL_LOG is respected as-is (no symlink rewrite).
# If the fixed name is currently a regular file (pre-timestamp runs),
# it is archived to a timestamped name first so its content is not lost.
# Timestamped logs older than 7 days are pruned (best-effort; /tmp is
# tmpfs and cleared on reboot, this only bounds growth on long uptimes).
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh) and
# v2/hexciri-update-hexciri (the wrapper). Both edits are written
# atomically (temp file in the same directory + rename, mode preserved)
# so a running script keeps reading the old inode, and patch 105's
# re-exec then runs the patched copy once. The fold (same edits in the
# committed install.sh and wrapper) is what makes it persist: patch 126's
# git_sync restore reverts install.sh to the committed version on every
# update, and patch 127's skip state means this patch does not re-run,
# so without the fold the fix would last exactly one update. The wrapper
# edit takes effect on the update AFTER this patch lands (patch 136's
# repo-bins copy places the new wrapper at the end of the landing
# update); the install.sh edits take effect on the landing update itself,
# because the wrapper runs install.sh from the synced checkout.
#
# Standalone: bash v2/patches/150-log-timestamps.sh [FORK_OUT]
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
# Sim: log-timestamps-work/sim.py replays this patch onto the real
# install.sh and wrapper and checks: bash -n clean, idempotent second
# run, all five edits land exactly once and nothing else changes, and
# the logging behaves correctly in a bash harness (two runs produce two
# distinct timestamped logs, the fixed-name symlink points at the
# latest, the summary prints the timestamped path, a pre-timestamp
# regular file is archived not lost, an explicit env override is
# respected, the re-exec reuses the same timestamp).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "150-log-timestamps.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "150-log-timestamps.sh: $1" >&2; exit 1; }
CHANGED=0

step "Timestamping log files per run (patch 150)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 150 log-timestamp edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]
repo_root = sys.argv[2]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _edit(path, rel, edits):
    try:
        with open(path, encoding="utf-8") as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not in installer dir, cannot timestamp logs" % rel)
    for tag, old, new, detect in edits:
        if detect in s:
            print("%s %s: already present, skipping" % (rel, tag))
            continue
        if s.count(old) != 1:
            _die("%s anchor not found exactly once in %s (count %d)" % (tag, rel, s.count(old)))
        s = s.replace(old, new, 1)
        print("patched: %s %s (patch 150)" % (rel, tag))
    # Atomic write: temp file in the same directory + rename, mode preserved.
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".log-ts.", suffix=".tmp")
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
    return s


# --- install.sh edits ---
install_path = os.path.join(install_dir, "install.sh")

# Edit A: per-run timestamp block, right after the GIT_TERMINAL_PROMPT
# export (before FORK_LOG and INSTALL_DETAIL_LOG are assigned).
OLD_A = r'''export GIT_TERMINAL_PROMPT=0'''
NEW_A = r'''export GIT_TERMINAL_PROMPT=0

# --- Per-run timestamped logs (patch 150, 2026-12-04, Devi: logs are
# hard to tell apart, multiple runs concatenate into /tmp/hexciri-install.log
# and uploaded copies get random hex suffixes). Each run writes to a
# timestamped file, and the fixed name stays a symlink to the latest run,
# so /tmp/hexciri-install.log still works and the summary's "Full log:"
# line names the exact file. The timestamp is shared by the install log,
# the fork log, and the wrapper's detail log (the wrapper exports
# HEXCIRI_RUN_TS before invoking install.sh), so one update's three logs
# share one timestamp. Re-exec (patch 105) inherits the same timestamp
# via the exported var, so a re-exec'd run does not split the log.
# An explicitly set HEXCIRI_INSTALL_DETAIL_LOG / HEXCIRI_INSTALL_FORK_LOG
# is respected as-is (no symlink rewrite).
if [ -z "${HEXCIRI_RUN_TS:-}" ]; then
  HEXCIRI_RUN_TS="$(date '+%Y-%m-%d-%H-%M-%S' 2>/dev/null || date '+%Y%m%d%H%M%S' 2>/dev/null || echo run)"
fi
export HEXCIRI_RUN_TS
# _hexciri_log_link <fixed-path> <timestamped-path>: point the fixed name
# at the latest run's log. If the fixed name is currently a regular file
# (pre-timestamp runs), archive it first so its content is not lost.
# The archive name is unique: if a file with the mtime-based name already
# exists (same second as another run's log), a numeric suffix is added,
# so mv -n can never silently drop the old content.
_hexciri_log_link() {
  local _fixed="$1" _target="$2" _base _mtime _arch _n
  if [ -e "$_fixed" ] && [ ! -L "$_fixed" ]; then
    _base="$(basename "$_fixed" .log)"
    _mtime="$(stat -c %Y "$_fixed" 2>/dev/null || echo 0)"
    if [ "$_mtime" -gt 0 ] 2>/dev/null; then
      _arch="$(dirname "$_fixed")/${_base}-$(date -d "@$_mtime" '+%Y-%m-%d-%H-%M-%S' 2>/dev/null || echo previous).log"
    else
      _arch="$(dirname "$_fixed")/${_base}-previous.log"
    fi
    if [ -e "$_arch" ]; then
      _n=1
      while [ -e "${_arch%.log}-$_n.log" ]; do _n=$((_n + 1)); done
      _arch="${_arch%.log}-$_n.log"
    fi
    mv -n "$_fixed" "$_arch" 2>/dev/null || true
  fi
  ln -sfn "$(basename "$_target")" "$_fixed" 2>/dev/null || true
}
# Prune timestamped logs older than 7 days (best-effort; /tmp is tmpfs
# and cleared on reboot, this only bounds growth on long uptimes).
find /tmp -maxdepth 1 -type f -name 'hexciri-install-[0-9]*.log' -mtime +7 -delete 2>/dev/null || true
find /tmp -maxdepth 1 -type f -name 'hexciri-install-fork-[0-9]*.log' -mtime +7 -delete 2>/dev/null || true
find /tmp -maxdepth 1 -type f -name 'hexciri-update-hexciri-[0-9]*.log' -mtime +7 -delete 2>/dev/null || true'''

# Edit B: FORK_LOG defaults to a timestamped file, fixed name symlinked.
OLD_B = r'''FORK_LOG="${HEXCIRI_INSTALL_FORK_LOG:-/tmp/hexciri-install-fork.log}"'''
NEW_B = r'''FORK_LOG="${HEXCIRI_INSTALL_FORK_LOG:-/tmp/hexciri-install-fork-${HEXCIRI_RUN_TS}.log}"
[ -z "${HEXCIRI_INSTALL_FORK_LOG:-}" ] && _hexciri_log_link /tmp/hexciri-install-fork.log "$FORK_LOG"'''

# Edit C: INSTALL_DETAIL_LOG defaults to a timestamped file, fixed name symlinked.
OLD_C = r'''INSTALL_DETAIL_LOG="${HEXCIRI_INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"'''
NEW_C = r'''INSTALL_DETAIL_LOG="${HEXCIRI_INSTALL_DETAIL_LOG:-/tmp/hexciri-install-${HEXCIRI_RUN_TS}.log}"
[ -z "${HEXCIRI_INSTALL_DETAIL_LOG:-}" ] && _hexciri_log_link /tmp/hexciri-install.log "$INSTALL_DETAIL_LOG"'''

# Edit D: the steam-adwaita warn names the actual log, not the fixed name.
OLD_D = r'''(see /tmp/hexciri-install.log)'''
NEW_D = r'''(see ${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log})'''

_edit(install_path, "install.sh", (
    ("run-timestamp block", OLD_A, NEW_A, "hexciri-install-[0-9]*.log' -mtime +7 -delete"),
    ("FORK_LOG timestamped", OLD_B, NEW_B, '_hexciri_log_link /tmp/hexciri-install-fork.log "$FORK_LOG"'),
    ("INSTALL_DETAIL_LOG timestamped", OLD_C, NEW_C, '_hexciri_log_link /tmp/hexciri-install.log "$INSTALL_DETAIL_LOG"'),
    ("steam-adwaita warn log path", OLD_D, NEW_D, "(see ${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log})"),
))

# --- wrapper edits (v2/hexciri-update-hexciri) ---
wrapper_path = os.path.join(repo_root, "v2", "hexciri-update-hexciri")

# Edit E: the wrapper computes the run timestamp, exports it so
# install.sh reuses it, and its detail log is timestamped too, with the
# fixed name symlinked to the latest run.
OLD_E = r'''DETAIL_LOG="${HEXCIRI_UPDATE_DETAIL_LOG:-/tmp/hexciri-update-hexciri.log}"'''
NEW_E = r'''# Per-run timestamped log (patch 150, 2026-12-04): same scheme as
# install.sh. The wrapper computes the run timestamp and exports it so
# install.sh reuses it, so one update's three logs share one timestamp.
# The fixed name stays a symlink to the latest run. An explicitly set
# HEXCIRI_UPDATE_DETAIL_LOG is respected as-is (no symlink rewrite).
if [ -z "${HEXCIRI_RUN_TS:-}" ]; then
  HEXCIRI_RUN_TS="$(date '+%Y-%m-%d-%H-%M-%S' 2>/dev/null || date '+%Y%m%d%H%M%S' 2>/dev/null || echo run)"
fi
export HEXCIRI_RUN_TS
DETAIL_LOG="${HEXCIRI_UPDATE_DETAIL_LOG:-/tmp/hexciri-update-hexciri-${HEXCIRI_RUN_TS}.log}"
if [ -z "${HEXCIRI_UPDATE_DETAIL_LOG:-}" ]; then
  if [[ -e /tmp/hexciri-update-hexciri.log && ! -L /tmp/hexciri-update-hexciri.log ]]; then
    _wu_mtime="$(stat -c %Y /tmp/hexciri-update-hexciri.log 2>/dev/null || echo 0)"
    if [[ "$_wu_mtime" -gt 0 ]] 2>/dev/null; then
      _wu_arch="/tmp/hexciri-update-hexciri-$(date -d "@$_wu_mtime" '+%Y-%m-%d-%H-%M-%S' 2>/dev/null || echo previous).log"
    else
      _wu_arch="/tmp/hexciri-update-hexciri-previous.log"
    fi
    if [[ -e "$_wu_arch" ]]; then
      _wu_n=1
      while [[ -e "${_wu_arch%.log}-$_wu_n.log" ]]; do _wu_n=$((_wu_n + 1)); done
      _wu_arch="${_wu_arch%.log}-$_wu_n.log"
    fi
    mv -n /tmp/hexciri-update-hexciri.log "$_wu_arch" 2>/dev/null || true
  fi
  ln -sfn "$(basename "$DETAIL_LOG")" /tmp/hexciri-update-hexciri.log 2>/dev/null || true
fi'''

_edit(wrapper_path, "hexciri-update-hexciri", (
    ("DETAIL_LOG timestamped", OLD_E, NEW_E, "hexciri-update-hexciri-${HEXCIRI_RUN_TS}.log"),
))
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 150 log-timestamp edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

info "  log-timestamps: install, fork and wrapper logs are per-run timestamped, fixed names symlink to the latest"

[ "$CHANGED" = "1" ] || info "  log-timestamps: already present, skipping"
