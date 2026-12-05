#!/usr/bin/env bash
# Hexciri fork patch 125: remove patch 119, it can never run again.
#
# The bug (2026-12-04, Devi, dokoz): patch 119-monitor-settings-fix.sh
# fails on every update after the first with "anchor not found exactly
# once in install.sh (count 0): Spicetify end / Nyxiri header", aborting
# the whole update. The anchor is the Spicetify step end (`  fi\nfi\n`)
# followed by a blank line and the Nyxiri plugins header. Patch 121
# replaced the 119 block in install.sh with its mirror block, and patch
# 122 inserted its block before the Nyxiri header, so the 119 anchor no
# longer exists as a contiguous string. Patch 119 checks for its MARKER
# first ("# --- Monitor settings: Settings is the only writer (patch
# 117"), which is absent because 121 replaced that block, so it does not
# skip; then it looks for the anchor, finds count 0, and dies. Restoring
# install.sh does not durably fix it: the next successful update
# re-inserts the 121/122 blocks and 119 fails again. The GitHub HEAD
# install.sh is pristine (anchor count 1), so this is purely a re-apply
# idempotency failure, not a bad anchor.
#
# The fix: patch 119 is removed from the MANIFEST (this commit), so it
# never runs again, and this patch fully supersedes it. Patch 121 covers
# everything 119 did:
#   1. install.sh healing, hyprland.lua require: 121 keeps it verbatim
#      (make sure hyprland.lua loads the generated Settings file).
#   2. install.sh healing, monitors.lua: 121 supersedes the
#      neutralisation with mirroring. Settings writes both monitors.lua
#      and hexciri-settings.lua from the same saved state, so they always
#      agree; a user who never configured monitors in Settings keeps
#      their manual monitors.lua untouched (deliberate, 121's design).
#   3. FORK_OUT template: the upstream monitors.lua template is
#      comment-only (every hl.monitor line commented out), so it has no
#      active rules and nothing in it can fight Settings. This patch
#      still replaces it with the neutral Settings-pointing comment, the
#      same step 119 did, so fresh installs lose nothing at all.
#
# This patch is a safety net as well as a removal: it performs 119's
# template step and ensures the install.sh monitor step is the 121
# mirror version (replacing a leftover 119 block if one is somehow still
# there, inserting fresh at the anchor if neither block is present).
# The anchor case deliberately WARNS and continues instead of dying:
# this patch exists to stop updates being blocked, and 121 (which runs
# before it in MANIFEST order) already fails loud on a genuine anchor
# drift, so a warn here cannot hide a real problem.
#
# General fix, not per-monitor: no monitor name, resolution, rate, or
# position is hardcoded anywhere.
#
# Standalone: bash v2/patches/125-remove-119.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on an
#   already-patched tree prints "already present, skipping" and changes
#   nothing. A file missing from FORK_OUT is warned and skipped (partial
#   sim trees).
#
# Sim: patch-125-work/sim.py replays this patch onto a pristine
# install.sh and onto install.sh already carrying the 121/122 blocks and
# checks: bash -n clean, idempotent second run, the 119 block replaced
# by the mirror block when present, the mirror block inserted fresh at
# the anchor when neither block is present, the 121 block left alone
# when already present, the FORK_OUT template replaced with the neutral
# comment, and the mirror step itself run against mock home dirs.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "125-remove-119.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "125-remove-119.sh: $1" >&2; exit 1; }
CHANGED=0

NEUTRAL_MONITORS='-- Monitor settings live in Hexciri Settings (Super+Ctrl+S).
-- This file is intentionally empty: Hexciri Settings is the only writer
-- for monitor mode, position, scale and rotation. It writes them to
-- ~/.config/hypr/hexciri-settings.lua, which loads after this file and
-- applies at boot. An older copy of this file had monitor rules here
-- that fought Settings (a drag could re-save a fallback 60Hz rate);
-- it is backed up alongside this file (.hexciri.bak).
'

# --- 1. FORK_OUT template: fresh installs get the neutral file (was 119 step 1) ---
step "Neutralising the monitors.lua template (patch 125, supersedes 119)"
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

# --- 2. install.sh: ensure the monitor step is the 121 mirror version ---
step "Ensuring the install.sh monitor step is the 121 mirror version (patch 125)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 125 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot ensure the mirror step" % rel)

MIRROR_MARKER = "Settings mirrors to monitors.lua (patch 121"
if MIRROR_MARKER in s:
    print("install.sh monitor step: mirror version already present, skipping")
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

# Case 1: a leftover patch 119 neutralisation block is present; replace
# just that block with the mirror step. The end is the patch 122 block if
# one is already there (122 inserts before the Nyxiri header, after the
# 119 block), else the Nyxiri header itself, so the 122 block is never
# swallowed by the replacement.
start_marker = "# --- Monitor settings: Settings is the only writer (patch 117, 2026-12-04) ---"
end_122 = "# --- Monitor boot recovery: re-apply stored config once per session (patch 122"
end_nyxiri = "# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---"
if start_marker in s:
    if s.count(start_marker) != 1:
        _die("patch 119 monitor block start marker found %d times, expected 1" % s.count(start_marker))
    start = s.index(start_marker)
    if end_122 in s[start:]:
        end = s.index(end_122, start)
    elif end_nyxiri in s[start:]:
        end = s.index(end_nyxiri, start)
    else:
        _die("patch 119 monitor block found but no 122 block or Nyxiri header after it")
    s = s[:start] + STEP + s[end:]
    changed = "replaced leftover 119 block"
else:
    # Case 2: no 119 block and no mirror step (fresh tree); insert at the
    # Spicetify/Nyxiri anchor. Deliberately warn-and-continue on a missing
    # anchor instead of dying: this patch exists to stop updates being
    # blocked, and patch 121 (earlier in MANIFEST order) already fails
    # loud on a genuine anchor drift.
    anchor = (
        '  fi\n'
        'fi\n'
        '\n'
        '# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---\n'
    )
    if s.count(anchor) != 1:
        print("WARN: anchor not found exactly once in %s (count %d): Spicetify end / Nyxiri header; leaving install.sh alone (patch 121 already installs the mirror step)" % (rel, s.count(anchor)))
        sys.exit(0)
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

print("patched: install.sh monitor mirror step ensured (patch 125, %s)" % changed)
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT"
[ "$_PY_RC" = "0" ] || die "patch 125 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
  *already\ present*) CHANGED=0 ;;
esac

if [ "$CHANGED" = "1" ]; then
  info "  monitor-mirror: install.sh monitor step is the 121 mirror version (patch 125, 119 removed)"
else
  info "  monitor-mirror: install.sh monitor step already the mirror version, skipping"
fi
