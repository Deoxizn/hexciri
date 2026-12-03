#!/usr/bin/env bash
# Hexciri fork patch 80: the placement step must ENABLE systemd-oomd,
# not just restart it.
#
# Patch 79 places the oomd config drop-in and try-restarts systemd-oomd.
# On Arch, systemd-oomd is DISABLED by default, so try-restart is a
# no-op on a machine where it never ran: oomctl then fails with
# "Could not activate remote peer 'org.freedesktop.oom1': activation
# request failed: unknown unit". Verified live 2026-11-28 on dokoz:
# oomctl failed until Devi ran `sudo systemctl enable --now
# systemd-oomd.service` by hand, which worked (symlinks created,
# service started). Everything else from patch 79 verified live the
# same morning (MemoryLow 805306368, journal 72M under the 100M cap,
# THP [madvise], nmi_watchdog 0, icons-sync.path enabled).
#
# The fix (one block added to patch 79's placement section, nothing
# else touched): after the oomd conf is placed, run
# `systemctl enable --now systemd-oomd.service` when EITHER the oomd
# conf changed OR oomd is not currently enabled. The OR matters: patch
# 79 already ran on existing installs, so a conf-changed-only gate
# would never fire for them; the not-enabled check catches already-
# placed installs too. Fresh installs get it on the conf-changed path.
# enable --now is idempotent (a no-op when already enabled) and
# starts a stopped oomd; the existing try-restart below still refreshes
# the thresholds on an already-running oomd after a conf change.
# Best-effort like the restarts: a failed enable only warns, it never
# aborts the update.
#
# Requires patch 79's placement section to already be present in
# v2/install.sh at apply time (apply.sh runs patches in numeric order,
# so 79 runs first). If the anchor is missing, this patch dies loudly
# rather than silently doing nothing.
#
# Standalone: bash v2/patches/80-oomd-enable.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "80-oomd-enable.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "80-oomd-enable.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. Add the oomd enable block to the placement step in v2/install.sh ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern).
step "Enabling systemd-oomd in the placement step"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 80 install.sh edit failed"; }
import sys

repo = sys.argv[1]
installer = repo + "/v2/install.sh"

MARKER = "sudo systemctl enable --now systemd-oomd.service 2>/dev/null"
# (The warn text below repeats the bare command for the user, so the
# marker keys on the code line with its 2>/dev/null suffix, which
# occurs exactly once.)
# The oomd restart comment as patch 79 inserted it. The apostrophe in
# "upstream's" needs the double-quoted line below.
ANCHOR = ('# systemd-oomd: restart only when the thresholds actually changed,\n'
          "# upstream's own check (PR #20426 migration): if oomd is already\n"
          '# running and oomctl does not show 60.00%/10s, it needs the restart\n'
          '# even when the conf file itself did not change (e.g. a previous run\n'
          '# installed it but the restart failed). try-restart, not restart:\n'
          '# on a machine where oomd is not running, nothing starts.\n')

NEW_BLOCK = r'''# systemd-oomd must be ENABLED, not just restarted: Arch ships it
# disabled by default, so try-restart is a no-op on a machine where
# it never ran (oomctl then fails with "unknown unit"). enable --now
# is idempotent and starts it when stopped. Gate: the oomd conf
# changed, or oomd is not currently enabled (catches installs where
# patch 79 already placed the conf but never enabled the service).
# Best-effort like the restarts below: a failed enable only warns.
if [ "$_OOMD_CHANGED" = "1" ] || ! systemctl is-enabled --quiet systemd-oomd.service 2>/dev/null; then
  sudo systemctl enable --now systemd-oomd.service 2>/dev/null && info "Enabled systemd-oomd (60%/10s protection now live)" || warn "could not enable systemd-oomd, run by hand: sudo systemctl enable --now systemd-oomd.service"
fi
'''

PLACEMENT_MARKER = "# --- Place staged system configs (patches 38, 39, 48, 55, 62, 63, 64, 65) ---"
RESTART_LINE = "systemctl try-restart systemd-oomd.service"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)

def _write_atomic(path, text):
    # Patch 105: atomic write (temp file in the same dir + os.replace).
    # A truncate-and-rewrite of v2/install.sh while bash is executing it
    # invalidates bash's file offset and crashes the running installer
    # (Dec 1 2026 laptop update + Dec 3 2026 fresh bootstrap both died at
    # the menu-jsonc heredoc, install.sh line 3288). os.replace swaps the
    # inode instead, so the running bash keeps reading the old, consistent
    # inode; install.sh re-execs itself after the patch phase to pick the
    # new code up. The target's mode is preserved on the new inode.
    import os
    import tempfile
    _dir = os.path.dirname(path) or "."
    _fd, _tmp = tempfile.mkstemp(dir=_dir, prefix=".hexciri-atomic-")
    try:
        with os.fdopen(_fd, "w") as _f:
            _f.write(text)
            _f.flush()
            os.fsync(_f.fileno())
        os.chmod(_tmp, os.stat(path).st_mode & 0o7777)
        os.replace(_tmp, path)
    except BaseException:
        try:
            os.unlink(_tmp)
        except OSError:
            pass
        raise


def _validate(text, where):
    if text.count(MARKER) != 1:
        _die('oomd enable call occurs %d times in %s, want exactly 1' % (text.count(MARKER), where))
    if text.count(ANCHOR) != 1:
        _die('oomd restart comment occurs %d times in %s, want exactly 1' % (text.count(ANCHOR), where))
    if text.count(RESTART_LINE) != 1:
        _die('oomd try-restart occurs %d times in %s, want exactly 1' % (text.count(RESTART_LINE), where))
    if text.count(PLACEMENT_MARKER) != 1:
        _die('placement-step marker occurs %d times in %s, want exactly 1' % (text.count(PLACEMENT_MARKER), where))


try:
    with open(installer) as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in repo, cannot add the oomd enable" % installer)

if MARKER in raw:
    print("install.sh oomd enable already present, skipping")
else:
    if raw.count(ANCHOR) != 1:
        _die('oomd restart comment occurs %d times, want exactly 1 (patch 79 placement step not applied?)' % raw.count(ANCHOR))
    raw = raw.replace(ANCHOR, NEW_BLOCK + ANCHOR, 1)
    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited install.sh on disk.
    _validate(raw, "edited text (not yet written)")
    _write_atomic(installer, raw)
    print("patched: install.sh placement step now enables systemd-oomd (patch 80)")

# --- final on-disk validation: the block must be present exactly once, the restart block intact ---
with open(installer) as f:
    raw = f.read()
_validate(raw, "v2/install.sh on disk")
print("install.sh edit verified (oomd enable present once, restart block intact)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. The edited installer must still parse ---
bash -n "$HEXCIRI_REPO_ROOT/v2/install.sh" || die "v2/install.sh fails bash -n after the oomd-enable edit"

printf 'oomd enable patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 80: placement step now enables systemd-oomd (was restart-only; Arch ships it disabled)"
