#!/usr/bin/env bash
# Hexciri fork patch 79: install.sh placement step for all staged
# system configs (patches 38, 39, 48, 55, 62, 63, 64, 65).
# One step, one patch: each of those patches stages files under
# FORK_OUT/etc/ (or FORK_OUT/default/systemd/system-sleep/ for 55)
# that do NOTHING until install.sh copies them to the live system --
# the placement copy above moves shell/default/themes/bin/install/
# icons/config/applications to /usr/share/hexciri and never touches
# etc/ or system-sleep. This patch adds that missing copy to
# v2/install.sh, inside the fork + placement guard, so it runs in
# full mode AND in --re-apply (patch-only hexciri update) mode, which
# is exactly when these files change. Patch 72 (CUPS) is already live
# on its own and needs no placement work; it is not touched.
#
# What activates, one line per patch:
# - 38 sddm-wait-drm: drop-in installed + daemon-reload, SDDM waits
#   for the real GPU driver before starting.
# - 39 lid-external-power: drop-in installed + logind reload, a closed
#   laptop on external power no longer suspends (reload, not restart:
#   restarting logind tears down the session).
# - 48 icons-sync: user path/service units installed to
#   ~/.config/systemd/user + user daemon-reload + enable --now of the
#   path unit, so installing an app auto-syncs its themed icon.
# - 55 power panel: sleep-stats hook installed to
#   /usr/lib/systemd/system-sleep/, the sleep row appears after a
#   suspend (on battery machines; the hook records nothing without a
#   battery, so installing it everywhere is safe).
# - 62 session MemoryLow 768M + oomd 60%/10s: five drop-ins installed
#   together + daemon-reload + oomd try-restart + user daemon-reload.
#   All five land together because the user.slice chain delegates the
#   768M budget down to session.slice.
# - 63 THP madvise + journal cap 100M: journald conf + tmpfiles conf
#   installed, journald restarted + journal vacuumed to 100M, THP mode
#   applied immediately via tmpfiles --create.
# - 64 NMI watchdog off: sysctl conf installed + applied via
#   systemd-sysctl (only when the conf changed or the live value is
#   still not 0, the upstream migration's condition).
# - 65 balanced on battery: tmpfiles conf installed + created, plus
#   the one-time fix for machines that already have a state.ini
#   (tmpfiles `f` never overwrites one): stop the daemon, flip
#   battery_aware=true to false (or add it under [State]), start the
#   daemon. A missing state.ini means a fresh install, where tmpfiles
#   already seeded the right value.
#
# General build, not per-machine (Devi 2026-11-28: Hexciri is a public
# project, hexciri.dirty.pizza, not built for just his hardware):
# nothing here gates on hostnames, hardware, or battery presence. The
# memory settings are the point for low-RAM CLUG hardware (most of it
# under 8 GiB): MemoryLow/oomd, the journal cap, and the shell memory
# savings must work on sub-8 GiB machines, so they are never skipped
# or soft-gated as "marginal on 32 GiB" -- his own machines are new
# and beefy, the CLUG refurbs are the audience.
#
# Idempotency: every file is installed only when its content differs
# from the live copy (cmp-skip), and every reload/restart runs only
# when a file it depends on actually changed (journald/oomd also get
# the upstream-style live-value checks). A second run changes nothing
# and restarts nothing. A staged file that should exist but does not
# dies loudly; a failed install or restart only warns, per the
# one-off-steps convention in install.sh.
#
# Test hooks (defaults are the live paths): HEXCIRI_SYSROOT prefixes
# every absolute system destination (DESTDIR-style, used by the patch
# sim's fake root), HEXCIRI_PROC_SYS overrides /proc/sys for the
# watchdog read. Both are unset in normal use.
#
# Standalone: bash v2/patches/79-etc-placement-step.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "79-etc-placement-step.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "79-etc-placement-step.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. Insert the placement step into v2/install.sh ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern).
step "Adding staged system-config placement step to v2/install.sh"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 79 install.sh edit failed"; }
import sys

repo = sys.argv[1]
installer = repo + "/v2/install.sh"

MARKER = "# --- Place staged system configs (patches 38, 39, 48, 55, 62, 63, 64, 65) ---"
ANCHOR = ('info "PASS: placement verified"\n'
          '\n'
          'fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)')

NEW_SECTION = r'''# --- Place staged system configs (patches 38, 39, 48, 55, 62, 63, 64, 65) ---
# Patches stage files under FORK_OUT/etc/ and FORK_OUT/default/systemd/
# that do nothing until they are copied to the live system: the placement
# copy above moves shell/default/themes/bin/install/icons/config/
# applications to /usr/share/hexciri and never touches etc/ or
# system-sleep. This is that missing copy, one step for all of them.
# It sits inside the fork + placement guard, so it runs in full mode
# AND in --re-apply (patch-only hexciri update) mode, which is exactly
# when these files change. A patch-only update is the whole point: the
# files land the first update after their patch, with no re-run needed.
#
# General build, not per-machine: nothing here gates on hostnames,
# hardware, or battery presence. The sleep-stats hook records nothing
# on a battery-less machine (its own battery reads fail clean), and the
# MemoryLow/oomd + journal settings are the point for low-RAM CLUG
# hardware (most of it under 8 GiB), not marginal extras for 32 GiB
# desktops, so they are never skipped on small machines.
#
# Idempotency: every file is installed only when its content differs
# from the live copy (cmp-skip), and every reload/restart runs only
# when a file it depends on actually changed (journald/oomd also get
# the upstream-style live-value checks). A second run changes nothing
# and restarts nothing. A staged file that should exist but does not
# dies loudly; a failed install or restart only warns, per the
# one-off-steps convention in install.sh.
#
# Test hooks (defaults are the live paths): HEXCIRI_SYSROOT prefixes
# every absolute system destination (DESTDIR-style, used by the patch
# sim's fake root), HEXCIRI_PROC_SYS overrides /proc/sys for the
# watchdog read. Both are unset in normal use.
step "Placing staged system configs (patches 38/39/48/55/62/63/64/65)"
sudo -v 2>/dev/null || warn "sudo timestamp refresh failed, staged system-config installs may be refused (re-run hexciri update)"
_SYSROOT="${HEXCIRI_SYSROOT:-}"
_PROC_SYS="${HEXCIRI_PROC_SYS:-/proc/sys}"
_SYSTEMD_CHANGED=0
_LOGIND_CHANGED=0
_OOMD_CHANGED=0
_JOURNALD_CHANGED=0
_SYSCTL_CHANGED=0
_THP_CHANGED=0
_POWER_CHANGED=0
_USER_CHANGED=0
# place_staged_system_file <fork-rel-path> <live-path> <mode> [changed-flag]
# sudo install, cmp-skip when the live copy is already identical. Dies
# when the staged file is missing: every file below is staged by a live
# patch, so a missing one means the fork is broken, never a skip.
place_staged_system_file() {
  local _rel="$1" _dest="$2" _mode="$3" _flag="${4:-}"
  local _src="$FORK_OUT/$_rel"
  [ -f "$_src" ] || die "staged system file missing: $_src (the patch that stages it did not run; refusing to place a partial set)"
  if [ -f "$_dest" ] && cmp -s "$_src" "$_dest"; then
    return 0
  fi
  if sudo install -Dm"$_mode" "$_src" "$_dest"; then
    info "Installed: $_dest"
    if [ -n "$_flag" ]; then
      printf -v "$_flag" 1
    fi
  else
    warn "could not install $_dest"
  fi
}
# place_staged_user_file <fork-rel-path> <live-path> <mode> [changed-flag]
# Same, but no sudo: user units live in $HOME and must stay user-owned.
place_staged_user_file() {
  local _rel="$1" _dest="$2" _mode="$3" _flag="${4:-}"
  local _src="$FORK_OUT/$_rel"
  [ -f "$_src" ] || die "staged user file missing: $_src (the patch that stages it did not run; refusing to place a partial set)"
  if [ -f "$_dest" ] && cmp -s "$_src" "$_dest"; then
    return 0
  fi
  if install -Dm"$_mode" "$_src" "$_dest"; then
    info "Installed: $_dest"
    if [ -n "$_flag" ]; then
      printf -v "$_flag" 1
    fi
  else
    warn "could not install $_dest"
  fi
}

# Patch 38: SDDM waits for the real GPU driver before starting.
place_staged_system_file "etc/systemd/system/sddm.service.d/10-hexciri-wait-drm.conf" "$_SYSROOT/etc/systemd/system/sddm.service.d/10-hexciri-wait-drm.conf" 644 _SYSTEMD_CHANGED
# Patch 39: a closed laptop on external power does not suspend.
place_staged_system_file "etc/systemd/logind.conf.d/30-lid-external-power.conf" "$_SYSROOT/etc/systemd/logind.conf.d/30-lid-external-power.conf" 644 _LOGIND_CHANGED
# Patch 62: session MemoryLow 768M + oomd 60%/10s. All five land
# together: the user.slice -> user-.slice -> user@.service chain
# delegates the 768M budget down to session.slice, so a partial set
# would silently cap the protection at the smallest ancestor.
place_staged_system_file "etc/systemd/oomd.conf.d/10-hexciri.conf" "$_SYSROOT/etc/systemd/oomd.conf.d/10-hexciri.conf" 644 _OOMD_CHANGED
place_staged_system_file "etc/systemd/system/user.slice.d/10-hexciri-memory.conf" "$_SYSROOT/etc/systemd/system/user.slice.d/10-hexciri-memory.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/user-.slice.d/10-hexciri-memory.conf" "$_SYSROOT/etc/systemd/system/user-.slice.d/10-hexciri-memory.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/user@.service.d/20-hexciri-memory.conf" "$_SYSROOT/etc/systemd/system/user@.service.d/20-hexciri-memory.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/user/session.slice.d/10-hexciri.conf" "$_SYSROOT/etc/systemd/user/session.slice.d/10-hexciri.conf" 644 _USER_CHANGED
# Patch 63: THP madvise + journal cap 100M.
place_staged_system_file "etc/systemd/journald.conf.d/10-hexciri.conf" "$_SYSROOT/etc/systemd/journald.conf.d/10-hexciri.conf" 644 _JOURNALD_CHANGED
place_staged_system_file "etc/tmpfiles.d/hexciri-thp.conf" "$_SYSROOT/etc/tmpfiles.d/hexciri-thp.conf" 644 _THP_CHANGED
# Patch 64: NMI watchdog off.
place_staged_system_file "etc/sysctl.d/99-hexciri-nmi-watchdog.conf" "$_SYSROOT/etc/sysctl.d/99-hexciri-nmi-watchdog.conf" 644 _SYSCTL_CHANGED
# Patch 65: balanced profile stays on balance_performance on battery.
place_staged_system_file "etc/tmpfiles.d/hexciri-power-profiles.conf" "$_SYSROOT/etc/tmpfiles.d/hexciri-power-profiles.conf" 644 _POWER_CHANGED
# Patch 55: sleep drain telemetry hook (pre/post suspend). Installed
# unconditionally: the hook itself records nothing on a battery-less
# machine, and the power panel only shows the sleep row when a
# last-sleep file exists.
place_staged_system_file "default/systemd/system-sleep/hexciri-sleep-stats" "$_SYSROOT/usr/lib/systemd/system-sleep/hexciri-sleep-stats" 755

# Reloads and restarts, only for what actually changed. Order:
# daemon-reload first (new unit files must be loaded before the
# services that read them are restarted), then the per-service
# restarts. Every restart is best-effort: a failed restart warns and
# the update continues, the files are already in place.
if [ "$_SYSTEMD_CHANGED" = "1" ] || [ "$_LOGIND_CHANGED" = "1" ] || [ "$_OOMD_CHANGED" = "1" ] || [ "$_JOURNALD_CHANGED" = "1" ]; then
  sudo systemctl daemon-reload 2>/dev/null && info "systemd daemon-reloaded (new drop-ins live)" || warn "daemon-reload failed, drop-ins apply at the next boot"
fi
if [ "$_LOGIND_CHANGED" = "1" ]; then
  # Reload, not restart: restarting logind tears down the session.
  # The new lid handling may only take effect on reboot (upstream's
  # migration checks it over busctl and sets reboot-required).
  sudo systemctl reload systemd-logind 2>/dev/null && info "Reloaded systemd-logind (closed-lid-on-external-power now ignored; may need a reboot to take effect)" || warn "could not reload systemd-logind, the lid setting applies at the next boot"
fi
if [ "$_JOURNALD_CHANGED" = "1" ]; then
  sudo systemctl restart systemd-journald.service 2>/dev/null && info "Restarted systemd-journald (100M cap now live)" || warn "could not restart systemd-journald, the 100M cap applies at the next journald restart"
  sudo journalctl --vacuum-size=100M 2>/dev/null && info "Vacuumed journal to 100M" || warn "journal vacuum failed, old journal files remain until the next vacuum"
fi
# systemd-oomd: restart only when the thresholds actually changed,
# upstream's own check (PR #20426 migration): if oomd is already
# running and oomctl does not show 60.00%/10s, it needs the restart
# even when the conf file itself did not change (e.g. a previous run
# installed it but the restart failed). try-restart, not restart:
# on a machine where oomd is not running, nothing starts.
_OOMD_RESTART=0
[ "$_OOMD_CHANGED" = "1" ] && _OOMD_RESTART=1
if [ "$_OOMD_RESTART" = "0" ] && systemctl is-active --quiet systemd-oomd.service 2>/dev/null && command -v oomctl >/dev/null 2>&1; then
  _OOMCTL_OUT="$(oomctl 2>/dev/null || true)"
  if [[ "$_OOMCTL_OUT" != *"Default Memory Pressure Limit: 60.00%"* || "$_OOMCTL_OUT" != *"Default Memory Pressure Duration: 10s"* ]]; then
    _OOMD_RESTART=1
  fi
  unset _OOMCTL_OUT
fi
if [ "$_OOMD_RESTART" = "1" ]; then
  sudo systemctl try-restart systemd-oomd.service 2>/dev/null && info "Restarted systemd-oomd (60%/10s now live)" || warn "could not restart systemd-oomd, the 60%/10s thresholds apply at the next oomd restart"
fi
# NMI watchdog: apply when the conf changed, or when the live value
# is still not 0 (upstream migration's condition). The conf line
# carries a leading `-`, so systemd-sysctl ignores the write on
# kernels without the watchdog instead of failing.
if [ "$_SYSCTL_CHANGED" = "1" ] || { [ -r "$_PROC_SYS/kernel/nmi_watchdog" ] && [ "$(cat "$_PROC_SYS/kernel/nmi_watchdog" 2>/dev/null)" != "0" ]; }; then
  if [ -x /usr/lib/systemd/systemd-sysctl ]; then
    sudo /usr/lib/systemd/systemd-sysctl "$_SYSROOT/etc/sysctl.d/99-hexciri-nmi-watchdog.conf" 2>/dev/null && info "Applied NMI watchdog off (kernel.nmi_watchdog=0)" || warn "could not apply the NMI watchdog sysctl, it applies at the next boot"
  else
    warn "/usr/lib/systemd/systemd-sysctl not found, NMI watchdog applies at the next boot"
  fi
fi
# THP madvise + power-profiles seed: tmpfiles --create is idempotent
# by nature (creates what is missing, rewrites the sysfs value to the
# same madvise), so it runs whenever its conf changed. The THP write
# is ignored cleanly on kernels built without THP.
if [ "$_THP_CHANGED" = "1" ]; then
  sudo /usr/bin/systemd-tmpfiles --create --boot "$_SYSROOT/etc/tmpfiles.d/hexciri-thp.conf" 2>/dev/null && info "Applied THP madvise (transparent_hugepage enabled now reads [madvise])" || warn "could not apply the THP tmpfiles conf, it applies at the next boot"
fi
if [ "$_POWER_CHANGED" = "1" ]; then
  sudo systemd-tmpfiles --create "$_SYSROOT/etc/tmpfiles.d/hexciri-power-profiles.conf" 2>/dev/null && info "Applied power-profiles tmpfiles seed" || warn "could not apply the power-profiles tmpfiles conf"
fi
# One-time fix for machines that already have a state.ini (patch 65):
# tmpfiles `f` never overwrites an existing file, so an existing
# state.ini with battery_aware=true keeps the downgrade. Fix it once
# here: stop the daemon (only if it is running), flip the line or add
# it under [State], start the daemon again. A missing file means a
# fresh install, where tmpfiles already seeded the right value.
_STATE_INI="$_SYSROOT/var/lib/power-profiles-daemon/state.ini"
if [ -f "$_STATE_INI" ]; then
  _PPD_ACTIVE=0
  systemctl is-active --quiet power-profiles-daemon.service 2>/dev/null && _PPD_ACTIVE=1
  if grep -q '^battery_aware=true' "$_STATE_INI"; then
    [ "$_PPD_ACTIVE" = "1" ] && sudo systemctl stop power-profiles-daemon.service 2>/dev/null || true
    if sudo sed -i 's/^battery_aware=.*/battery_aware=false/' "$_STATE_INI"; then
      info "Fixed: battery_aware=false in $_STATE_INI (was true)"
    else
      warn "could not edit $_STATE_INI, balanced profile still downgrades on battery"
    fi
    [ "$_PPD_ACTIVE" = "1" ] && sudo systemctl start power-profiles-daemon.service 2>/dev/null || true
  elif ! grep -q '^battery_aware=' "$_STATE_INI"; then
    [ "$_PPD_ACTIVE" = "1" ] && sudo systemctl stop power-profiles-daemon.service 2>/dev/null || true
    if grep -q '^\[State\]' "$_STATE_INI"; then
      if sudo sed -i '/^\[State\]/a battery_aware=false' "$_STATE_INI"; then
        info "Added battery_aware=false under [State] in $_STATE_INI"
      else
        warn "could not edit $_STATE_INI"
      fi
    else
      if printf '[State]\nbattery_aware=false\n' | sudo tee -a "$_STATE_INI" >/dev/null; then
        info "Added [State] battery_aware=false to $_STATE_INI"
      else
        warn "could not edit $_STATE_INI"
      fi
    fi
    [ "$_PPD_ACTIVE" = "1" ] && sudo systemctl start power-profiles-daemon.service 2>/dev/null || true
  fi
  unset _PPD_ACTIVE
fi
unset _STATE_INI
# Patch 48: icons-sync path/service units. Files go to the user's
# systemd dir (no sudo, must stay user-owned); the reload + enable
# need a user bus, so they are skipped with a warning when there is
# none (upstream's own check, PR #20426 migration).
place_staged_user_file "etc/systemd/user/hexciri-icons-sync.path" "$HOME/.config/systemd/user/hexciri-icons-sync.path" 644 _USER_CHANGED
place_staged_user_file "etc/systemd/user/hexciri-icons-sync.service" "$HOME/.config/systemd/user/hexciri-icons-sync.service" 644 _USER_CHANGED
if [ "$_USER_CHANGED" = "1" ]; then
  if systemctl --user show-environment >/dev/null 2>&1; then
    systemctl --user daemon-reload 2>/dev/null && info "User systemd daemon-reloaded (session.slice + icons-sync units live)" || warn "user daemon-reload failed, session.slice + icons-sync units apply at the next login"
    systemctl --user enable --now hexciri-icons-sync.path 2>/dev/null && info "Enabled icons-sync path unit (icons sync on app install)" || warn "could not enable hexciri-icons-sync.path, run by hand: systemctl --user enable --now hexciri-icons-sync.path"
  else
    warn "no user systemd bus, icons-sync units installed but not enabled (run by hand after login: systemctl --user enable --now hexciri-icons-sync.path)"
  fi
fi
unset _SYSROOT _PROC_SYS _SYSTEMD_CHANGED _LOGIND_CHANGED _OOMD_CHANGED _JOURNALD_CHANGED _SYSCTL_CHANGED _THP_CHANGED _POWER_CHANGED _USER_CHANGED _OOMD_RESTART
'''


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


GUARD = 'fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)'
PASSLINE = 'info "PASS: placement verified"'
NEEDLES = ('place_staged_system_file "etc/systemd/system/sddm.service.d/10-hexciri-wait-drm.conf"',
           'place_staged_system_file "etc/systemd/logind.conf.d/30-lid-external-power.conf"',
           'place_staged_system_file "etc/systemd/oomd.conf.d/10-hexciri.conf"',
           'place_staged_system_file "etc/systemd/system/user.slice.d/10-hexciri-memory.conf"',
           'place_staged_system_file "etc/systemd/system/user-.slice.d/10-hexciri-memory.conf"',
           'place_staged_system_file "etc/systemd/system/user@.service.d/20-hexciri-memory.conf"',
           'place_staged_system_file "etc/systemd/user/session.slice.d/10-hexciri.conf"',
           'place_staged_system_file "etc/systemd/journald.conf.d/10-hexciri.conf"',
           'place_staged_system_file "etc/tmpfiles.d/hexciri-thp.conf"',
           'place_staged_system_file "etc/sysctl.d/99-hexciri-nmi-watchdog.conf"',
           'place_staged_system_file "etc/tmpfiles.d/hexciri-power-profiles.conf"',
           'place_staged_system_file "default/systemd/system-sleep/hexciri-sleep-stats"',
           'place_staged_user_file "etc/systemd/user/hexciri-icons-sync.path"',
           'place_staged_user_file "etc/systemd/user/hexciri-icons-sync.service"',
           'systemctl try-restart systemd-oomd.service',
           'systemctl reload systemd-logind',
           'journalctl --vacuum-size=100M',
           'battery_aware=false')

def _validate(text, where):
    # The full 3-line ANCHOR no longer exists after the edit by design
    # (the new section sits between the info line and the guard fi), so
    # validate the parts, not the joined anchor.
    if text.count(MARKER) != 1:
        _die('placement-step marker occurs %d times in %s, want exactly 1' % (text.count(MARKER), where))
    if text.count(GUARD) != 1:
        _die('fork-placement-guard fi occurs %d times in %s, want exactly 1' % (text.count(GUARD), where))
    if text.count(PASSLINE) != 1:
        _die('placement-verified info line occurs %d times in %s, want exactly 1' % (text.count(PASSLINE), where))
    for needle in NEEDLES:
        if needle not in text:
            _die('patched install.sh lacks %r (%s)' % (needle, where))

try:
    with open(installer) as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in repo, cannot add the placement step" % installer)

if MARKER in raw:
    print("install.sh placement step already present, skipping")
else:
    if raw.count(ANCHOR) != 1:
        _die('anchor "PASS: placement verified" + fork-placement-guard fi occurs %d times, want exactly 1' % raw.count(ANCHOR))
    raw = raw.replace(ANCHOR, 'info "PASS: placement verified"\n\n' + NEW_SECTION + '\n' + GUARD, 1)
    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited install.sh on disk.
    _validate(raw, "edited text (not yet written)")
    _write_atomic(installer, raw)
    print("patched: install.sh placement step added (patches 38/39/48/55/62/63/64/65)")

# --- final on-disk validation: the section must be present exactly once, the guard intact ---
with open(installer) as f:
    raw = f.read()
_validate(raw, "v2/install.sh on disk")
print("install.sh edit verified (section present once, guard intact, all 14 staged files + restarts present)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. The edited installer must still parse ---
bash -n "$HEXCIRI_REPO_ROOT/v2/install.sh" || die "v2/install.sh fails bash -n after the placement-step edit"

printf 'etc placement step patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 79: install.sh placement step added for staged system configs (patches 38/39/48/55/62/63/64/65)"
