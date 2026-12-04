#!/usr/bin/env bash
# Hexciri fork patch 117: monitor settings are owned by Settings alone.
#
# The bug (2026-12-04, Devi, dokoz): the DP 4K monitor reverted to 60Hz
# (from 144 set) and the HDMI monitor lost its position every reboot, so
# the mouse could not cross monitors and Devi had to reposition HDMI by
# hand in Settings each boot. Three halves, all addressed:
#
#   1. Drag loop (fixed in the Settings app, not here): a drag in
#      Settings re-saved the LIVE refresh rate, so a drag while the
#      display ran a 60Hz fallback baked 3840x2160@60.00 into
#      hexciri-settings.json and it re-applied every boot.
#      PaneDisplays.qml now keeps the saved mode on a drag (or omits
#      it when nothing was ever chosen) instead of baking in the live
#      rate. Only the rate dropdown changes mode.
#   2. Boot re-apply (this patch, install.sh step): the stored monitor
#      config only takes effect at boot if hyprland.lua loads the
#      generated Settings file. Settings appends the require line when
#      it saves a change, but it can go missing (a re-fork replacing
#      hyprland.lua). This step makes sure
#      require("hypr.hexciri-settings") is at the end of
#      ~/.config/hypr/hyprland.lua, so the saved rate and position
#      apply at boot.
#   3. monitors.lua (this patch): the static ~/.config/hypr/monitors.lua
#      could still hold monitor rules that fought Settings. This step
#      neutralises it when it holds any active line (backed up first),
#      and the FORK_OUT template is replaced with the same neutral
#      comment, so fresh installs get it too.
#
# General fix, not per-monitor: no monitor name, resolution or rate is
# hardcoded anywhere. The same loop bites any multi-monitor install
# whose display runs a fallback rate while its saved mode is faster.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh) and
# $FORK_OUT/config/hypr/monitors.lua. install.sh is the running script;
# the edit is written atomically (temp file in the same directory +
# rename, mode preserved) so the running bash keeps reading the old
# inode, and patch 105's re-exec then runs the patched copy once.
# The installer steps sit outside the REAPPLY-guarded region, like the
# Settings and dracut steps, so they also heal already-installed
# machines on their next update, not just fresh installs. Idempotent,
# and they never die the install: failures warn and the rest still lands.
#
# Standalone: bash v2/patches/117-monitor-settings-fix.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: monitor-settings-fix-work/sim.py replays this patch onto a
# pristine install.sh and a mock FORK_OUT and checks: bash -n clean,
# idempotent second run, the monitors.lua template replaced, the
# installer step inserted once; and the inserted step itself run
# against mock home dirs: an active monitors.lua is backed up and
# neutralised, an all-comment one is left alone, a missing
# hyprland.lua require is appended (with backup), a present require
# is left alone, and a second run changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "117-monitor-settings-fix.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "117-monitor-settings-fix.sh: $1" >&2; exit 1; }
CHANGED=0

NEUTRAL_MONITORS='-- Monitor settings live in Hexciri Settings (Super+Ctrl+S).
-- This file is intentionally empty: Hexciri Settings is the only writer
-- for monitor mode, position, scale and rotation. It writes them to
-- ~/.config/hypr/hexciri-settings.lua, which loads after this file and
-- applies at boot. An older copy of this file had monitor rules here
-- that fought Settings (a drag could re-save a fallback 60Hz rate);
-- it is backed up alongside this file (.hexciri.bak).
'

# --- 1. FORK_OUT template: fresh installs get the neutral file ---
step "Neutralising the monitors.lua template (patch 117)"
_MON_TPL="$FORK_OUT/config/hypr/monitors.lua"
if [ ! -f "$_MON_TPL" ]; then
  warn "  $_MON_TPL not in fork output, skipping (partial sim tree)"
elif [ "$(cat "$_MON_TPL")" = "$(printf '%s' "$NEUTRAL_MONITORS")" ]; then
  info "  monitors.lua template: already neutral, skipping"
else
  printf '%s' "$NEUTRAL_MONITORS" > "$_MON_TPL"
  info "  monitors.lua template: replaced with the neutral Settings-pointing version"
  CHANGED=1
fi
unset _MON_TPL

# --- 2. install.sh: the two healing steps, after the Spicetify step ---
step "Adding the monitor-settings healing steps to install.sh (patch 117)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 117 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot add the monitor steps" % rel)

MARKER = "# --- Monitor settings: Settings is the only writer (patch 117"
if MARKER in s:
    print("install.sh monitor steps: already present, skipping")
    sys.exit(0)

STEP = r'''# --- Monitor settings: Settings is the only writer (patch 117, 2026-12-04) ---
# DP 4K reverted to 60Hz and HDMI lost its position every reboot (Devi,
# dokoz): a drag in Settings re-saved the LIVE refresh rate, so a drag
# while the display ran a 60Hz fallback baked 3840x2160@60.00 into
# hexciri-settings.json; and the static ~/.config/hypr/monitors.lua could
# still hold monitor rules that fought Settings. The drag loop itself is
# fixed in the Settings app (PaneDisplays.qml keeps the saved mode on a
# drag); this step heals the other two halves on every invocation, fresh
# install and update alike, so already-installed machines are fixed by
# their next update, not just fresh installs. It sits outside the
# REAPPLY-guarded region, like the Settings and dracut steps.
#   1. monitors.lua: if it holds any active (non-comment) line, back it
#      up once and replace it with a neutral comment pointing at
#      Settings. An all-comment file is already neutral and is left alone.
#   2. hyprland.lua: make sure it loads the generated Settings file
#      (require("hypr.hexciri-settings")), so the stored monitor config
#      actually applies at boot. Same line Settings itself appends; this
#      heals machines where it went missing. Idempotent, never dies the
#      install: failures warn and the rest still lands.
_MON_NEUTRAL="$HOME/.config/hypr/monitors.lua"
if [ -f "$_MON_NEUTRAL" ] && grep -Eqv '^[[:space:]]*(--.*)?$' "$_MON_NEUTRAL"; then
  _MON_BAK="$_MON_NEUTRAL.hexciri.bak"
  if [ -e "$_MON_BAK" ]; then
    _MON_BAK="$_MON_NEUTRAL.hexciri.bak.$(date +%Y%m%d%H%M%S)"
  fi
  if cp -a "$_MON_NEUTRAL" "$_MON_BAK" 2>/dev/null; then
    cat > "$_MON_NEUTRAL" <<'LUA'
-- Monitor settings live in Hexciri Settings (Super+Ctrl+S).
-- This file is intentionally empty: Hexciri Settings is the only writer
-- for monitor mode, position, scale and rotation. It writes them to
-- ~/.config/hypr/hexciri-settings.lua, which loads after this file and
-- applies at boot. An older copy of this file had monitor rules here
-- that fought Settings (a drag could re-save a fallback 60Hz rate);
-- it is backed up alongside this file (.hexciri.bak).
LUA
    info "  monitors: neutralised $_MON_NEUTRAL (had monitor rules fighting Settings; backup: $_MON_BAK)"
  else
    warn "  monitors: could not back up $_MON_NEUTRAL, leaving it alone (check the file by hand)"
  fi
  unset _MON_BAK
fi
unset _MON_NEUTRAL
_HYPR_MAIN="$HOME/.config/hypr/hyprland.lua"
if [ -f "$_HYPR_MAIN" ] && ! grep -q 'require("hypr.hexciri-settings")' "$_HYPR_MAIN"; then
  _HYPR_BAK="$_HYPR_MAIN.hexciri.bak"
  if [ -e "$_HYPR_BAK" ]; then
    _HYPR_BAK="$_HYPR_MAIN.hexciri.bak.$(date +%Y%m%d%H%M%S)"
  fi
  if cp -a "$_HYPR_MAIN" "$_HYPR_BAK" 2>/dev/null; then
    if { printf '%s\n' "" "-- Load settings written by the Settings app (hexciri-settings:managed)." 'require("hypr.hexciri-settings")' >> "$_HYPR_MAIN"; } 2>/dev/null; then
      info "  monitors: $_HYPR_MAIN now loads hypr.hexciri-settings (stored monitor config applies at boot; backup: $_HYPR_BAK)"
    else
      warn "  monitors: could not append the Settings require to $_HYPR_MAIN, stored monitor config may not apply at boot"
    fi
  else
    warn "  monitors: could not back up $_HYPR_MAIN, leaving it alone (check the file by hand)"
  fi
  unset _HYPR_BAK
fi
unset _HYPR_MAIN

'''

anchor = (
    '  fi\n'
    'fi\n'
    '\n'
    '# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---\n'
)
if s.count(anchor) != 1:
    _die("anchor not found exactly once in %s (count %d): Spicetify end / Nyxiri header" % (rel, s.count(anchor)))
s = s.replace(anchor, '  fi\nfi\n\n' + STEP + '# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---\n', 1)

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

print("patched: install.sh monitor-settings healing steps (patch 117)")
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 117 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

info "  monitor-settings-fix: Settings owns monitor config; monitors.lua neutralised, hyprland.lua loads the generated Settings file"
