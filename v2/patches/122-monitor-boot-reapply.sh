#!/usr/bin/env bash
# Hexciri fork patch 122: recover monitors Hyprland brought up with the
# wrong mode at boot.
#
# The bug (2026-12-04, Devi, dokoz): the stored monitor config is correct
# (hexciri-settings.json has DP VG28UQL1A at 3840x2160@144.00, position
# 1080x0, scale 1.25; Dell P2212H at 1920x1080@60.00, position 0x0) and the
# generated hexciri-settings.lua has the same correct rules, and hyprctl
# monitors shows 144Hz and the right positions right now. But on every
# boot DP comes up at 60Hz with the wrong position, and Devi has to set
# 144Hz by hand. The workspace rules do not apply at boot either (DP
# starts at WS4, not WS1). A hyprctl reload changes nothing once it is
# already correct, so the config itself is fine.
#
# Root cause class: boot timing. Hyprland evaluates the monitor rules at
# config load, before a display's EDID is fully read (or before the DP
# link is stable), so the requested mode is not yet in the mode list and
# Hyprland falls back to a mode the monitor does report (60Hz) and a
# default position. The connector never drops afterwards, so no hotplug
# fires and nothing re-evaluates the rule; only a reload re-reads the
# EDID and applies the stored mode. Same family as omarchy#6701 (monitor
# came up with NO mode at all, fixed by the monitor-modeless recovery
# daemon), but Devi's case is the wrong-mode variant, so the existing
# modeless check (width == 0 or height == 0) does not fire for him.
#
# The fix (this patch + one new file):
#   - v2/hexciri-hyprland-monitor-recover (new): a small Python script
#     that runs once per session, shortly after startup. It waits until
#     every stored monitor is detected (a display behind a converter can
#     be seconds late, and the other monitor's position is anchored
#     against it, so reloading before it appears cannot fix the layout),
#     then compares the live monitor state (hyprctl) against the stored
#     Settings config and, only when an enabled monitor disagrees with
#     what is stored, reloads the Hyprland config (up to 3 times, with
#     backoff). It never touches disabled monitors, never loops forever
#     (a global timeout bounds the wait), respects the reload guard
#     (waits out a package transaction), and exits quietly when there is
#     nothing stored or Hyprland cannot answer. It is a no-op on a
#     machine whose boot application already succeeded.
#   - install.sh healing step (this patch, outside the REAPPLY guard,
#     so updates heal too): installs the recovery script to
#     /usr/share/hexciri/bin/ and makes sure the placed defaults
#     autostart launches it once per session, right after the
#     monitor-watch line. Fresh installs get both from this same
#     step (it runs after the fork output is placed).
#   - The script is added to the light-sync list in install.sh so a
#     later update keeps it in sync with the repo.
#
# General fix, not per-monitor: no monitor name, port, resolution or
# rate is hardcoded anywhere. The comparison reads the stored Settings
# state (desc: or connector keys) and the live hyprctl output.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. The installer step sits outside the
# REAPPLY-guarded region, like the Settings and dracut steps, so it
# also heals already-installed machines on their next update, not
# just fresh installs. Idempotent, and it never dies the install:
# failures warn and the rest still lands.
#
# Standalone: bash v2/patches/122-monitor-boot-reapply.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Anchor fix (2026-12-04): the light-sync anchor used to be the bare
# `hexciri-font-maple-cn-present; do`, which counts 2 in the committed
# install.sh because patch 136's repo-bins placement loop duplicates the
# same bin list (`for _rb in ...`). The anchor now names the `_ls_f`
# loop variable so it matches only the `--light-sync` branch.
#
# Sim: monitor-boot-reapply-work/sim.py replays this patch onto a
# pristine install.sh and a mock FORK_OUT and checks: bash -n clean,
# idempotent second run, the light-sync list gains the new script, the
# installer step inserted once; and the inserted step itself run
# against mock home dirs: the recovery script is installed to the
# mock bin dir when it differs and left alone when it matches, the
# placed defaults autostart gains the launch line after the
# monitor-watch line (once, with backup), a present launch line is
# left alone, a second run changes nothing; and the recovery script
# itself (unit-tested in sim.py): it does nothing when live matches
# stored, reloads once when a monitor is at the wrong rate/position,
# waits for a late display before reloading and then reloads once it
# appears, gives up after the timeout when a display never appears,
# skips disabled and disconnected monitors, and exits quietly with
# no stored config.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "122-monitor-boot-reapply.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "122-monitor-boot-reapply.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: light-sync list + the boot-recovery healing step ---
step "Adding the monitor boot-recovery step to install.sh (patch 122)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 122 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot add the boot-recovery step" % rel)

MARKER = "# --- Monitor boot recovery: re-apply stored config once per session (patch 122"
if MARKER in s:
    print("install.sh boot-recovery step: already present, skipping")
    sys.exit(0)

# --- 1. Light-sync list: keep the new script in sync with the repo ---
# The anchor names the loop variable `_ls_f` because the same bin list
# also appears in patch 136's repo-bins placement loop (`for _rb in ...`),
# so the bare `hexciri-font-maple-cn-present; do` counts 2 in the
# committed install.sh and the patch died on every update. Only the
# `--light-sync` branch (`_ls_f`) is the light-sync list; the placement
# loop must not gain the recovery script (the healing step below installs
# it on full install and re-apply).
LS_OLD = "for _ls_f in hexciri-update-hexciri hexciri-theme-ansi hexciri-theme-color hexciri-theme-link hexciri-web-search hexciri-settings-tabs hexciri-launch-settings hexciri-font-maple-cn-present; do"
LS_NEW = "for _ls_f in hexciri-update-hexciri hexciri-theme-ansi hexciri-theme-color hexciri-theme-link hexciri-web-search hexciri-settings-tabs hexciri-launch-settings hexciri-font-maple-cn-present hexciri-hyprland-monitor-recover; do"
if "hexciri-hyprland-monitor-recover" in s:
    print("light-sync list: already has hexciri-hyprland-monitor-recover, skipping")
elif s.count(LS_OLD) != 1:
    _die("light-sync list anchor not found exactly once in %s (count %d)" % (rel, s.count(LS_OLD)))
else:
    s = s.replace(LS_OLD, LS_NEW, 1)
    print("light-sync list: added hexciri-hyprland-monitor-recover")

STEP = r'''# --- Monitor boot recovery: re-apply stored config once per session (patch 122, 2026-12-04) ---
# The stored monitor config is correct and applies on a reload, but on
# some machines Hyprland evaluates the rules at boot before the EDID is
# fully read, so it falls back to 60Hz and a default position and never
# re-evaluates (no hotplug fires afterwards). The fix is a small
# once-per-session recovery script, v2/hexciri-hyprland-monitor-recover:
# it compares the live monitor state against the stored Settings config
# and reloads the Hyprland config only when an enabled monitor disagrees
# with what is stored. This step (outside the REAPPLY guard, like the
# Settings and dracut steps) heals fresh installs and updates alike:
#   1. Install the recovery script to $HEXCIRI_PATH/bin/ from the
#      repo (only when it differs, so a re-run is a no-op).
#   2. Make sure the placed defaults autostart launches it once per
#      session, right after the monitor-watch line (backed up first).
#      A present launch line is left alone. Idempotent, never dies the
#      install: failures warn and the rest still lands.
_RECOVER_SRC="$HEXCIRI_REPO_ROOT/v2/hexciri-hyprland-monitor-recover"
_RECOVER_BIN="$HEXCIRI_PATH/bin/hexciri-hyprland-monitor-recover"
if [ -f "$_RECOVER_SRC" ]; then
  if ! cmp -s "$_RECOVER_SRC" "$_RECOVER_BIN" 2>/dev/null; then
    if sudo install -Dm755 "$_RECOVER_SRC" "$_RECOVER_BIN" 2>/dev/null; then
      info "  monitors: installed $_RECOVER_BIN (boot-time recovery for wrong-mode monitors)"
    else
      warn "  monitors: could not install $_RECOVER_BIN, boot recovery will not run"
    fi
  fi
else
  warn "  monitors: $_RECOVER_SRC not in the installer tree, boot recovery will not run"
fi
unset _RECOVER_SRC _RECOVER_BIN
_AUTO_DST="$HEXCIRI_PATH/default/hypr/autostart.lua"
if [ -f "$_AUTO_DST" ] && ! grep -q 'hexciri-hyprland-monitor-recover' "$_AUTO_DST"; then
  if grep -q 'hexciri-hyprland-monitor-watch' "$_AUTO_DST"; then
    _AUTO_TMP="$(mktemp)"
    if awk '{print} /hexciri-hyprland-monitor-watch/ && !done {print "  hl.exec_cmd(o.launch(\"hexciri-hyprland-monitor-recover\"))"; done=1}' "$_AUTO_DST" > "$_AUTO_TMP" 2>/dev/null; then
      _AUTO_BAK="$_AUTO_DST.hexciri.bak"
      if [ -e "$_AUTO_BAK" ]; then
        _AUTO_BAK="$_AUTO_DST.hexciri.bak.$(date +%Y%m%d%H%M%S)"
      fi
      if sudo cp -a "$_AUTO_DST" "$_AUTO_BAK" 2>/dev/null && sudo tee "$_AUTO_DST" < "$_AUTO_TMP" >/dev/null 2>&1; then
        info "  monitors: $_AUTO_DST now launches hexciri-hyprland-monitor-recover at boot (backup: $_AUTO_BAK)"
      else
        warn "  monitors: could not add the recovery launch to $_AUTO_DST, boot recovery will not run"
      fi
      unset _AUTO_BAK
    else
      warn "  monitors: could not stage the autostart edit for $_AUTO_DST, boot recovery will not run"
    fi
    rm -f "$_AUTO_TMP"
    unset _AUTO_TMP
  else
    warn "  monitors: $_AUTO_DST has no monitor-watch line, leaving it alone (check the file by hand)"
  fi
fi
unset _AUTO_DST

'''

anchor = '# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---\n'
if s.count(anchor) != 1:
    _die("anchor not found exactly once in %s (count %d): Nyxiri plugins header" % (rel, s.count(anchor)))
s = s.replace(anchor, STEP + anchor, 1)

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

print("patched: install.sh monitor boot-recovery step (patch 122)")
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 122 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

info "  monitor-boot-reapply: stored monitor config is re-applied once per session when the boot application failed"

[ "$CHANGED" = "1" ] || info "  monitor-boot-reapply: already present, skipping"
