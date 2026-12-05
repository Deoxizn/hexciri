#!/usr/bin/env bash
# Hexciri fork patch 121: monitors.lua mirrors the Settings monitor config.
#
# The bug (2026-12-04, Devi, dokoz): after patch 119, the refresh rate held
# at 144Hz and the workspace rules stuck, but the monitor POSITION still
# reset every reboot. The workspace rules live only in the generated
# ~/.config/hypr/hexciri-settings.lua, and they persisted, which proves that
# file loads. The mode held because both files agreed on 144Hz. The position
# lost because the two files disagreed: Settings said Dell 0x0 / DP 1080x0,
# while a hand-edited monitors.lua said HDMI 1920x0 / DP auto. The "auto"
# position and mirrored layout in monitors.lua overrode the saved positions
# even though the generated file loads last. Patch 119 neutralised
# monitors.lua empty, but a hand-edited copy could still fight Settings.
#
# The fix (Devi's suggestion, adopted): monitors.lua mirrors the Settings
# monitor config. Settings is the single writer; it writes BOTH files from
# the same saved state, so they always agree. Both files carry the same
# explicit mode, position, scale, transform, and HDR parameters, so
# whichever loads last the layout is correct, and if the generated file
# fails to load, monitors.lua still has the right settings. The Settings
# app writes both files on every save (store.cpp applyState); this patch
# heals the mirror on every invocation, fresh install and update alike, so
# already-installed machines with a hand-edited or stale monitors.lua are
# fixed by their next update. It sits outside the REAPPLY-guarded region,
# like the Settings and dracut steps.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh). It
# replaces the patch 119 neutralisation healing step with the mirroring
# healing step; if the 119 step is not found (fresh tree), it inserts the
# mirroring step at the same anchor (after Spicetify, before Nyxiri).
# install.sh is the running script; the edit is written atomically (temp
# file in the same directory + rename, mode preserved) so the running bash
# keeps reading the old inode, and patch 105's re-exec then runs the
# patched copy once.
#
# General fix, not per-monitor: no monitor name, resolution, rate, or
# position is hardcoded anywhere. The mirror is generated from the user's
# own saved Settings config, so every user's monitors.lua matches their
# own layout, never Devi's.
#
# Standalone: bash v2/patches/121-monitor-mirror.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on an
#   already-patched tree prints "already present, skipping" and changes
#   nothing. A file missing from FORK_OUT is warned and skipped (partial
#   sim trees); a present file whose anchor is not found dies, so a real
#   upstream drift fails loud instead of shipping unpatched.
#
# Sim: monitor-position-fix-work/sim.py replays this patch onto a pristine
# install.sh and a mock FORK_OUT and checks: bash -n clean, idempotent
# second run, the 119 neutralisation block replaced by the mirror block,
# the mirror block inserted fresh when 119 is absent; and the inserted step
# itself run against mock home dirs: a hand-edited monitors.lua is backed
# up and replaced by the mirror from hexciri-settings.lua, an already
# mirrored monitors.lua is left alone, no generated config leaves
# monitors.lua alone, and the hyprland.lua require is appended when
# missing and left alone when present.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "121-monitor-mirror.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "121-monitor-mirror.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: replace the 119 neutralisation step with mirroring ---
step "Mirroring monitors.lua from the Settings config (patch 121)"
_INSTALL_SH="$INSTALLER_DIR/install.sh"
[ -f "$_INSTALL_SH" ] || die "install.sh not found at $_INSTALL_SH"

_PY_OUT="$(mktemp)"
python3 - "$_INSTALL_SH" > "$_PY_OUT" 2>&1 <<'PY' || true
import os, stat, sys, tempfile

path = sys.argv[1]
rel = os.path.relpath(path)
try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except OSError as e:
    print("ERROR: cannot read %s: %s" % (rel, e), file=sys.stderr)
    sys.exit(1)

def _die(msg):
    print("ERROR: %s" % msg, file=sys.stderr)
    sys.exit(1)

# Idempotency first: if the mirror step is already here, change nothing.
if "Settings mirrors to monitors.lua (patch 121" in s:
    print("already present, skipping")
    sys.exit(0)

STEP = r'''# --- Monitor settings: Settings mirrors to monitors.lua (patch 121, 2026-12-04) ---
# Settings is the only writer of monitor config, and it writes TWO files
# from the same saved state so they always agree: the generated
# ~/.config/hypr/hexciri-settings.lua (loaded last) and the Hyprland-native
# ~/.config/hypr/monitors.lua (loaded at hyprland.lua:22). Patch 119
# neutralised monitors.lua empty, but a hand-edited copy (or a stale Screens
# copy) could still fight Settings: its position "auto" and mirrored layout
# overrode the saved positions even though the generated file loaded last,
# so the rate held at 144Hz and the workspace rules stuck but the position
# reset every reboot. Mirroring removes the conflict: both files carry the
# same explicit mode, position, scale, transform, and HDR parameters, so
# whichever loads last the layout is correct, and if the generated file
# fails to load, monitors.lua still has the right settings. The Settings app
# writes both files on every save; this step heals the mirror on every
# invocation, fresh install and update alike, so already-installed machines
# are fixed by their next update. It sits outside the REAPPLY-guarded
# region, like the Settings and dracut steps.
#   1. monitors.lua: if the generated hexciri-settings.lua has monitor
#      rules, rebuild monitors.lua from them (backed up once if it differs).
#      If there is no generated monitor config, leave monitors.lua alone,
#      so a manual config for a user who does not use Settings is kept.
#   2. hyprland.lua: make sure it loads the generated Settings file
#      (require("hypr.hexciri-settings")), so the stored monitor config
#      actually applies at boot. Same line Settings itself appends; this
#      heals machines where it went missing. Idempotent, never dies the
#      install: failures warn and the rest still lands.
_MON_GEN="$HOME/.config/hypr/hexciri-settings.lua"
_MON_MIRROR="$HOME/.config/hypr/monitors.lua"
if [ -f "$_MON_GEN" ] && grep -q '^hl\.monitor(' "$_MON_GEN" 2>/dev/null; then
  _MON_TMP="$(mktemp "$HOME/.config/hypr/.monitors.lua.XXXXXX" 2>/dev/null || mktemp)"
  {
    printf '%s\n' '-- Generated by Settings (hexciri-settings:managed). Do not edit by hand.'
    printf '%s\n' '-- Mirror of the monitor rules in hexciri-settings.lua; Settings writes both'
    printf '%s\n' '-- files from the same saved config, so they always agree. Change monitors'
    printf '%s\n' '-- in the Settings app, not here.'
    printf '\n'
    grep '^hl\.monitor(' "$_MON_GEN"
  } > "$_MON_TMP" 2>/dev/null
  if [ -s "$_MON_TMP" ]; then
    if [ ! -f "$_MON_MIRROR" ] || ! cmp -s "$_MON_TMP" "$_MON_MIRROR"; then
      if [ -f "$_MON_MIRROR" ]; then
        _MON_BAK="$_MON_MIRROR.hexciri.bak"
        if [ -e "$_MON_BAK" ]; then
          _MON_BAK="$_MON_MIRROR.hexciri.bak.$(date +%Y%m%d%H%M%S)"
        fi
        if cp -a "$_MON_MIRROR" "$_MON_BAK" 2>/dev/null; then
          if mv -f "$_MON_TMP" "$_MON_MIRROR" 2>/dev/null; then
            info "  monitors: mirrored $_MON_MIRROR from the generated Settings file (backup: $_MON_BAK)"
          else
            warn "  monitors: could not write $_MON_MIRROR, leaving it alone (check the file by hand)"
            rm -f "$_MON_TMP"
          fi
        else
          warn "  monitors: could not back up $_MON_MIRROR, leaving it alone (check the file by hand)"
          rm -f "$_MON_TMP"
        fi
        unset _MON_BAK
      else
        if mv -f "$_MON_TMP" "$_MON_MIRROR" 2>/dev/null; then
          info "  monitors: wrote $_MON_MIRROR from the generated Settings file"
        else
          warn "  monitors: could not write $_MON_MIRROR, leaving it alone (check the file by hand)"
          rm -f "$_MON_TMP"
        fi
      fi
    else
      rm -f "$_MON_TMP"
    fi
  else
    rm -f "$_MON_TMP"
  fi
fi
unset _MON_TMP _MON_GEN _MON_MIRROR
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

install_dir = os.path.dirname(path)

# Case 1: the patch 119 neutralisation block is present; replace it whole.
start_marker = "# --- Monitor settings: Settings is the only writer (patch 117, 2026-12-04) ---"
end_marker = "# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---"
if start_marker in s and end_marker in s:
    if s.count(start_marker) != 1:
        _die("patch 119 monitor block start marker found %d times, expected 1" % s.count(start_marker))
    start = s.index(start_marker)
    end = s.index(end_marker, start)
    s = s[:start] + STEP + s[end:]
    changed = "replaced 119 neutralisation"
else:
    # Case 2: no 119 block (fresh tree); insert at the Spicetify/Nyxiri anchor.
    anchor = (
        '  fi\n'
        'fi\n'
        '\n'
        '# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---\n'
    )
    if s.count(anchor) != 1:
        _die("anchor not found exactly once in %s (count %d): Spicetify end / Nyxiri header" % (rel, s.count(anchor)))
    s = s.replace(anchor, '  fi\nfi\n\n' + STEP + '# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---\n', 1)
    changed = "inserted fresh"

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

print("patched: install.sh monitor mirror healing step (patch 121, %s)" % changed)
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 121 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
  *already\ present*) CHANGED=0 ;;
esac

if [ "$CHANGED" = "1" ]; then
  info "  monitor-mirror: install.sh now mirrors monitors.lua from the generated Settings file (patch 121)"
else
  info "  monitor-mirror: install.sh mirror step already present, skipping"
fi
