#!/usr/bin/env bash
# Hexciri fork patch 138: never let hyprland.lua require a Settings file
# that does not exist.
#
# The bug (2026-12-04, Kitten's PC, fresh install 2026-12-03): Hyprland
# errors on every startup:
#   /home/brtykttn/.config/hypr/hyprland.lua:35: module
#   'hypr.hexciri-settings' not found:
#     no file '/home/brtykttn/.local/state/hypr/hexciri-settings.lua'
#     no file '/home/brtykttn/.local/state/hexciri/toggles/hypr/hypr/hexciri-settings.lua'
#     (29 more...)
# The update itself ran clean; the error is at Hyprland startup only.
#
# Root cause: two writers, one file, no creator. Patch 121's healing
# step appends require("hypr.hexciri-settings") to hyprland.lua on every
# install and update, and the Settings app's ensureRequired() does the
# same on save. But nothing creates the required file:
# ~/.config/hypr/hexciri-settings.lua is written only by the Settings app,
# on save (store.cpp applyState, managedLuaPath). On a fresh install where
# Settings was never opened, the file is absent while the require is
# present, so Hyprland errors on every boot. Same class as the lpmd
# fresh-install gap (patch 130): the installer assumes a file another
# component creates.
#
# The fix (this patch, one new healing step in install.sh):
#   1. If the generated file is missing or empty, write the default the
#      Settings renderer produces for an empty state (header comments
#      only, valid Lua, applies nothing). An existing file is never
#      touched: Settings owns it and rewrites it on save.
#   2. Make the require pcall-safe in hyprland.lua. A bare require of a
#      missing file errors the whole Hyprland config; pcall lets it fail
#      silently. The pcall form keeps the exact substring
#      require("hypr.hexciri-settings") so patch 121's grep and the
#      Settings app's ensureRequired() still recognise the require as
#      present and never append a second one. A bare require line is
#      rewritten to the pcall form (backed up first); a missing require
#      is appended in pcall form; a pcall form already present is left
#      alone. A bare require in another form (indented, trailing
#      comment) is left alone: the default file from step 1 makes it
#      resolve, and rewriting a line whose shape is unknown risks the
#      config.
#
# General fix, not per-machine: no monitor name, port, resolution or
# rate is hardcoded anywhere. The default file carries no monitor rules,
# so Hyprland's own defaults apply until the user saves in Settings.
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
# Standalone: bash v2/patches/138-settings-lua-default.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: settings-lua-default-work/sim.py replays this patch onto a
# pristine install.sh and a mock FORK_OUT and checks: bash -n clean,
# idempotent second run, the step inserted once before the Nyxiri
# header (after the 121 step when present); and the inserted step
# itself run against mock home dirs: fresh install (no settings file,
# no require) creates the default file and appends the pcall form,
# update (settings file with monitor rules, bare require) leaves the
# file byte-identical and rewrites the require to pcall with a backup,
# pcall form already present is left alone, a bare require in another
# form is left alone, a missing hyprland.lua changes nothing, an empty
# settings file gains the default header, and a second run changes
# nothing; and the default file content is byte-identical to the
# Settings renderer's empty-state output.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "138-settings-lua-default.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "138-settings-lua-default.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: the Settings-file default healing step ---
step "Adding the Settings-file default step to install.sh (patch 138)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 138 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot add the Settings-file default step" % rel)

MARKER = "# --- Settings file default: never let hyprland.lua require a file that does not exist (patch 138"
if MARKER in s:
    print("install.sh Settings-file default step: already present, skipping")
    sys.exit(0)

STEP = r'''# --- Settings file default: never let hyprland.lua require a file that does not exist (patch 138, 2026-12-04) ---
# Kitten's PC, fresh install: Hyprland errors on every startup, module
# 'hypr.hexciri-settings' not found, because hyprland.lua requires it
# but ~/.config/hypr/hexciri-settings.lua does not exist. Patch 121's
# healing step appends the require on every install and update, and the
# Settings app's ensureRequired() does the same on save, but nothing
# creates the file: only the Settings app writes it, on save. On a fresh
# install where Settings was never opened, the file is absent while the
# require is present. Same class as the lpmd fresh-install gap (patch
# 130). This step (outside the REAPPLY guard, like the Settings and
# dracut steps) heals fresh installs and updates alike:
#   1. If the generated file is missing or empty, write the default the
#      Settings renderer produces for an empty state (header comments
#      only, valid Lua, applies nothing). An existing file is never
#      touched: Settings owns it and rewrites it on save.
#   2. Make the require pcall-safe in hyprland.lua: a bare require of a
#      missing file errors the whole Hyprland config, while pcall lets
#      it fail silently. The pcall form keeps the exact substring
#      require("hypr.hexciri-settings") so patch 121's grep and the
#      Settings app's ensureRequired() still recognise the require as
#      present and never append a second one. A bare require line is
#      rewritten to the pcall form (backed up first); a missing require
#      is appended in pcall form; a pcall form already present is left
#      alone. A bare require in another form is left alone: the default
#      file above makes it resolve. Idempotent, never dies the install:
#      failures warn and the rest still lands.
_GEN="$HOME/.config/hypr/hexciri-settings.lua"
if [ ! -s "$_GEN" ]; then
  if mkdir -p "$HOME/.config/hypr" 2>/dev/null; then
    if { printf '%s\n' '-- Generated by Settings (hexciri-settings:managed). Do not edit by hand.' '-- Every value here was set from the Settings app; change it there, or' '-- delete a line to hand that setting back to your own config.' > "$_GEN"; } 2>/dev/null; then
      info "  monitors: wrote default $_GEN (no saved Settings state yet; Settings rewrites it on save)"
    else
      warn "  monitors: could not write default $_GEN, Hyprland may error on the missing Settings file (check the file by hand)"
    fi
  else
    warn "  monitors: could not create $HOME/.config/hypr, Hyprland may error on the missing Settings file"
  fi
fi
unset _GEN
_HYPR_MAIN="$HOME/.config/hypr/hyprland.lua"
if [ -f "$_HYPR_MAIN" ]; then
  if grep -q 'pcall(function() require("hypr.hexciri-settings") end)' "$_HYPR_MAIN" 2>/dev/null; then
    : # already pcall-safe, nothing to do
  elif grep -qx 'require("hypr.hexciri-settings")' "$_HYPR_MAIN" 2>/dev/null; then
    _HYPR_BAK="$_HYPR_MAIN.hexciri.bak"
    if [ -e "$_HYPR_BAK" ]; then
      _HYPR_BAK="$_HYPR_MAIN.hexciri.bak.$(date +%Y%m%d%H%M%S)"
    fi
    if cp -a "$_HYPR_MAIN" "$_HYPR_BAK" 2>/dev/null; then
      if sed -i 's|^require("hypr.hexciri-settings")$|pcall(function() require("hypr.hexciri-settings") end)|' "$_HYPR_MAIN" 2>/dev/null && grep -q 'pcall(function() require("hypr.hexciri-settings") end)' "$_HYPR_MAIN" 2>/dev/null; then
        info "  monitors: $_HYPR_MAIN now loads hypr.hexciri-settings via pcall (missing file cannot error Hyprland; backup: $_HYPR_BAK)"
      else
        warn "  monitors: could not rewrite the Settings require in $_HYPR_MAIN to pcall, leaving it alone (check the file by hand)"
      fi
    else
      warn "  monitors: could not back up $_HYPR_MAIN, leaving it alone (check the file by hand)"
    fi
    unset _HYPR_BAK
  elif grep -q 'require("hypr.hexciri-settings")' "$_HYPR_MAIN" 2>/dev/null; then
    : # bare require present in another form; the default file above makes it resolve, leave it
  else
    _HYPR_BAK="$_HYPR_MAIN.hexciri.bak"
    if [ -e "$_HYPR_BAK" ]; then
      _HYPR_BAK="$_HYPR_MAIN.hexciri.bak.$(date +%Y%m%d%H%M%S)"
    fi
    if cp -a "$_HYPR_MAIN" "$_HYPR_BAK" 2>/dev/null; then
      if { printf '%s\n' "" "-- Load settings written by the Settings app (hexciri-settings:managed)." 'pcall(function() require("hypr.hexciri-settings") end)' >> "$_HYPR_MAIN"; } 2>/dev/null; then
        info "  monitors: $_HYPR_MAIN now loads hypr.hexciri-settings via pcall (backup: $_HYPR_BAK)"
      else
        warn "  monitors: could not append the Settings require to $_HYPR_MAIN, stored monitor config may not apply at boot"
      fi
    else
      warn "  monitors: could not back up $_HYPR_MAIN, leaving it alone (check the file by hand)"
    fi
    unset _HYPR_BAK
  fi
fi
unset _HYPR_MAIN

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

print("patched: install.sh Settings-file default step (patch 138)")
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 138 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

info "  settings-lua-default: hyprland.lua never requires a Settings file that does not exist"

[ "$CHANGED" = "1" ] || info "  settings-lua-default: already present, skipping"
