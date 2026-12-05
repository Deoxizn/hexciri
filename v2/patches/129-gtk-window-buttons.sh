#!/usr/bin/env bash
# Hexciri fork patch 129: hide the GTK/Firefox header-bar close button.
#
# Upstream #20787 (commit 1fa1edbdf, 2026-12-04): GTK and Firefox leave
# their close button out of the header bar, because windows are closed,
# moved and tiled with keybindings and Omarchy's titlebar. Patch 118
# ported only the helpers.lua hunk (self_framed_apps drops the GNOME
# header-bar apps, so Disks and Papers take the Hyprland titlebar). The
# other half, the gsettings that actually removes the button, had no
# home in a FORK_OUT patch: the first-run script
# install/user/first-run/gtk-window-buttons.sh, its provision-first-run
# step, and the migration migrations/1795967957.sh. The fork has no
# migrations runner, so the migration is ported inline in install.sh
# (patches 86/94 precedent), in the placement step.
#
# What this patch adds, in the placement step of install.sh (so it runs
# on fresh installs and on every update, including --re-apply, which
# skips the provision section where the GTK theme step lives):
#   * Reads the current button-layout (live bus when present, else
#     dbus-run-session, the same pattern as the GTK theme step).
#   * Sets it to ":" (empty) when it is still GNOME's default
#     'appmenu:close', or when it cannot be read (no dconf value yet
#     on a fresh install, treated as the default). This is the upstream
#     migration's condition, and it also covers fresh installs, whose
#     layout is the GNOME default.
#   * Leaves it alone when it is already ":" or when the user picked a
#     different layout.
# Until this lands, GTK/Firefox keep their own header-bar close button,
# and Disks/Papers get a double header (Hyprland titlebar above their
# own) from the helpers.lua hunk alone.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. FORK_OUT is accepted but unused.
#
# Standalone: bash v2/patches/129-gtk-window-buttons.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: parked-items-work/sim-129.py replays this patch onto a pristine
# install.sh and checks: bash -n clean, idempotent second run, the
# block inserted once in the placement section (before the fork +
# placement guard fi, after the patch 94 block); and the block itself
# run against mock homes with a fake gsettings: GNOME default
# 'appmenu:close' is set to ":", an already-empty layout is left
# alone, a user-picked layout is left alone, and an unreadable layout
# (no dconf) is set to ":".

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "129-gtk-window-buttons.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "129-gtk-window-buttons.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: hide the GTK/Firefox header-bar close button (patch 129) ---
step "Adding the GTK window-buttons step to install.sh (patch 129, upstream #20787)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 129 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot add the GTK window-buttons step" % rel)

MARKER = "# Patch 129: hide the GTK/Firefox header-bar close button"
if MARKER in s:
    print("install.sh GTK window-buttons step: already present, skipping")
    sys.exit(0)

STEP = r'''# Patch 129: hide the GTK/Firefox header-bar close button (upstream #20787).
# Windows are closed, moved and tiled with keybindings and Hexciri's
# titlebar, so GTK apps and Firefox leave their own close button out of
# the header bar. This is the inline install.sh follow-up to patch 118
# (which ported only the helpers.lua hunk): the fork has no migrations
# runner, so the upstream migration lives here, in the placement step,
# where it runs on fresh installs and on every update (including
# --re-apply, which skips the provision section where the GTK theme
# step lives). It only changes the layout when it is still GNOME's
# default 'appmenu:close', leaving a layout the user picked alone; an
# unreadable layout (no dconf value yet on a fresh install) is treated
# as the default and set. Same live-bus / dbus-run-session pattern as
# the GTK theme step. Until this lands, GTK/Firefox keep their own
# header-bar close button, and Disks/Papers get a double header
# (Hyprland titlebar above their own) from the helpers.lua hunk alone.
step "Hiding GTK/Firefox header-bar close button (patch 129, upstream #20787)"
_gtk_buttons_current=""
if [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
  _gtk_buttons_current="$(gsettings get org.gnome.desktop.wm.preferences button-layout 2>/dev/null || echo "")"
elif command -v dbus-run-session >/dev/null 2>&1; then
  _gtk_buttons_current="$(dbus-run-session -- gsettings get org.gnome.desktop.wm.preferences button-layout 2>/dev/null || echo "")"
fi
if [ "$_gtk_buttons_current" = "'appmenu:close'" ] || [ -z "$_gtk_buttons_current" ]; then
  if [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    gsettings set org.gnome.desktop.wm.preferences button-layout ":" 2>/dev/null && info "GTK window buttons: button-layout set to empty (close button hidden in GTK/Firefox header bars)" || warn "could not set GTK button-layout, GTK/Firefox keep their header-bar close button"
  elif command -v dbus-run-session >/dev/null 2>&1; then
    dbus-run-session -- gsettings set org.gnome.desktop.wm.preferences button-layout ":" 2>/dev/null && info "GTK window buttons: button-layout set to empty (close button hidden in GTK/Firefox header bars)" || warn "could not set GTK button-layout, GTK/Firefox keep their header-bar close button"
  else
    warn "no DBus session and no dbus-run-session, GTK button-layout not set (GTK/Firefox keep their header-bar close button)"
  fi
elif [ "$_gtk_buttons_current" = "':'" ]; then
  info "GTK window buttons: button-layout already empty (kept)"
else
  info "GTK window buttons: button-layout is $_gtk_buttons_current (user-picked, kept)"
fi
unset _gtk_buttons_current

'''

anchor = (
    'unset _MTL_SYSROOT _MTL_CPUINFO _MTL_POWER_SUPPLY _MTL_CONFIG _MTL_DROPIN_DIR _MTL_DROPIN _MTL_DROPIN_CONTENT _MTL_CPU_MODEL _MTL_IS_INTEL _MTL_HAS_BATTERY\n'
    '\n'
    'fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)\n'
)
if s.count(anchor) != 1:
    _die("anchor not found exactly once in %s (count %d): patch 94 unset / fork+placement guard fi" % (rel, s.count(anchor)))
s = s.replace(anchor, 'unset _MTL_SYSROOT _MTL_CPUINFO _MTL_POWER_SUPPLY _MTL_CONFIG _MTL_DROPIN_DIR _MTL_DROPIN _MTL_DROPIN_CONTENT _MTL_CPU_MODEL _MTL_IS_INTEL _MTL_HAS_BATTERY\n\n' + STEP + 'fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)\n', 1)

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.129.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, stat.S_IMODE(os.stat(path).st_mode))
    os.replace(tmp, path)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
print("patched: GTK window-buttons step inserted")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched install.sh must still parse, step intact ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 129 edit"
grep -Fq '# Patch 129: hide the GTK/Firefox header-bar close button' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 129 marker"
[ "$(grep -Fc '# Patch 129: hide the GTK/Firefox header-bar close button' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh patch 129 marker occurs more than once"
grep -Fq 'gsettings set org.gnome.desktop.wm.preferences button-layout ":"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 129 gsettings set"
grep -Fq "gsettings get org.gnome.desktop.wm.preferences button-layout" "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 129 gsettings get"
grep -Fq "fi # end fork + placement guard" "$INSTALLER_DIR/install.sh" || die "install.sh lost the fork+placement guard fi"

printf 'gtk-window-buttons patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 129: GTK/Firefox header-bar close button hidden (upstream #20787 migration, inline in install.sh)"
