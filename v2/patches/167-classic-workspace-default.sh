#!/usr/bin/env bash
# Hexciri fork patch 167: heal installed Classic workspaces files that
# mark every workspace default, so boot lands on WS 1.
#
# The bug (2026-12-04, dokoz, dual monitor): DP-4 started on WS 4 at
# boot instead of WS 1. Two causes, both now fixed: a saved "Scrolling"
# layout override for WS 4 in ~/.local/state/hexciri/workspace-layouts/
# (removed by hand on the machine), and the Nyxiri workspaces plugin
# template hypr/workspaces-classic.lua, whose live loop marked ALL ten
# workspaces default = true with no monitor:
#   for i = 1, 10 do
#       hl.workspace_rule({ workspace = tostring(i), default = true, persistent = true })
#   end
# With every workspace default, Hyprland picks an arbitrary one at
# boot. The 4.5 file hypr/workspaces.lua has the same bug over 1-20,
# and the commented monitor-pinning examples in both files repeat it
# (every workspace of each range default).
#
# The template is fixed at the source (nyxiri-workspaces nyx: only
# workspace 1 is the default in the generic loop, only the first
# workspace of each range is the default in the examples, the rest are
# persistent only). But the plugin's scripts/setup-classic.sh installs
# these files into ~/.config/hypr/ only when they are missing, so a
# machine that already has the buggy copy keeps it forever.
#
# The fix (this patch, one new healing step in install.sh):
# for each of ~/.config/hypr/workspaces-classic.lua,
# workspaces-classic.bak, workspaces.lua and workspaces.bak, if the file
# still has the buggy all-default loop and no live monitor pinning, the
# loop is rewritten so only workspace 1 is the default and the rest are
# persistent only. A file the user has customized (monitor pinning, app
# pins, any live monitor = line, e.g. Devi's WS 1 default on DP-4 and
# WS 6 on HDMI-A-2) is left byte-identical; a file that is already
# fixed is left alone; a missing file changes nothing. The .bak copies
# are healed too, so a mode switch cannot resurrect the bug. The
# update's own Hyprland reload at the end applies the healed rules.
#
# General fix, not per-machine: no monitor name, port, resolution or
# rate is hardcoded anywhere. Single-monitor installs (the common
# case) get WS 1 as the only default; a dual-monitor machine with the
# generic loop gets WS 1 on the primary monitor, and per-monitor
# defaults stay a user edit, as the template's examples show.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. The installer step sits outside the
# REAPPLY-guarded region, like the Settings step (patch 138), so it
# also heals already-installed machines on their next update, not
# just fresh installs. Idempotent, and it never dies the install:
# failures warn and the rest still lands.
#
# Standalone: bash v2/patches/167-classic-workspace-default.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: classic-workspace-default-work/sim.py replays this patch onto a
# pristine install.sh and a mock FORK_OUT and checks: bash -n clean,
# idempotent second run, the step inserted once before the Nyxiri
# header; and the inserted step itself run against mock home dirs:
# buggy classic file (1-10 all default) healed to only WS 1 default,
# buggy 4.5 file (1-20 all default) healed the same way, a Devi-style
# pinned file left byte-identical, an already-fixed file left alone,
# a buggy .bak healed, a missing file changes nothing, a buggy loop
# with uncommented app pins keeps the pins, and a second run changes
# nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "167-classic-workspace-default.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "167-classic-workspace-default.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: the Classic workspaces default healing step ---
step "Adding the Classic workspaces default step to install.sh (patch 167)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 167 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot add the Classic workspaces default step" % rel)

MARKER = "# --- Classic workspaces default: only one default workspace per monitor (patch 167"
if MARKER in s:
    print("install.sh Classic workspaces default step: already present, skipping")
    sys.exit(0)

STEP = r'''# --- Classic workspaces default: only one default workspace per monitor (patch 167, 2026-12-04) ---
# DP-4 started on WS 4 at boot instead of WS 1. One cause was the
# Nyxiri workspaces plugin template hypr/workspaces-classic.lua, whose
# live loop marked ALL ten workspaces default = true with no monitor,
# so Hyprland picked an arbitrary workspace at boot; the 4.5 file
# hypr/workspaces.lua repeats it over 1-20. The template is fixed at
# the source (nyxiri-workspaces), but setup-classic.sh only installs
# these files when they are missing, so a machine that already has the
# buggy copy keeps it forever. This step (outside the REAPPLY guard,
# like the Settings step) heals the installed copies on every update:
# for each of ~/.config/hypr/workspaces-classic.lua,
# workspaces-classic.bak, workspaces.lua and workspaces.bak, if the file
# still has the buggy all-default loop and no live monitor pinning, the
# loop is rewritten so only workspace 1 is the default and the rest are
# persistent only. A file the user has customized (monitor pinning, app
# pins, any live monitor = line) is left byte-identical; a file that is
# already fixed is left alone; a missing file changes nothing. The .bak
# copies are healed too, so a mode switch cannot resurrect the bug. The
# update's own Hyprland reload at the end applies the healed rules.
# Idempotent, never dies the install: failures warn and the rest lands.
for _WS_F in "$HOME/.config/hypr/workspaces-classic.lua" "$HOME/.config/hypr/workspaces-classic.bak" "$HOME/.config/hypr/workspaces.lua" "$HOME/.config/hypr/workspaces.bak"; do
  if [ -f "$_WS_F" ] \
    && { grep -qx 'for i = 1, 10 do' "$_WS_F" 2>/dev/null || grep -qx 'for i = 1, 20 do' "$_WS_F" 2>/dev/null; } \
    && grep -qx '    hl.workspace_rule({ workspace = tostring(i), default = true, persistent = true })' "$_WS_F" 2>/dev/null \
    && ! grep -v '^[[:space:]]*--' "$_WS_F" 2>/dev/null | grep -q 'monitor ='; then
    _WS_BAK="$_WS_F.hexciri.bak"
    [ -e "$_WS_BAK" ] && _WS_BAK="$_WS_F.hexciri.bak.$(date +%Y%m%d%H%M%S)"
    if cp -a "$_WS_F" "$_WS_BAK" 2>/dev/null; then
      if sed -i -e 's|^for i = 1, 10 do$|hl.workspace_rule({ workspace = "1", default = true, persistent = true })\nfor i = 2, 10 do|' -e 's|^for i = 1, 20 do$|hl.workspace_rule({ workspace = "1", default = true, persistent = true })\nfor i = 2, 20 do|' -e 's|hl.workspace_rule({ workspace = tostring(i), default = true, persistent = true })|hl.workspace_rule({ workspace = tostring(i), default = false, persistent = true })|' "$_WS_F" 2>/dev/null \
        && ! grep -qx 'for i = 1, 10 do' "$_WS_F" 2>/dev/null && ! grep -qx 'for i = 1, 20 do' "$_WS_F" 2>/dev/null \
        && { grep -qx 'for i = 2, 10 do' "$_WS_F" 2>/dev/null || grep -qx 'for i = 2, 20 do' "$_WS_F" 2>/dev/null; } \
        && [ "$(grep -v '^[[:space:]]*--' "$_WS_F" 2>/dev/null | grep -c 'default = true')" = "1" ]; then
        info "  workspaces: $_WS_F now defaults only workspace 1 (backup: $_WS_BAK)"
      else
        cp -a "$_WS_BAK" "$_WS_F" 2>/dev/null
        warn "  workspaces: could not heal $_WS_F, left alone (backup: $_WS_BAK)"
      fi
    else
      warn "  workspaces: could not back up $_WS_F, leaving it alone"
    fi
    unset _WS_BAK
  fi
done
unset _WS_F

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

print("patched: install.sh Classic workspaces default step (patch 167)")
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 167 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

info "  classic-workspace-default: installed Classic workspaces files no longer default every workspace"

[ "$CHANGED" = "1" ] || info "  classic-workspace-default: already present, skipping"
