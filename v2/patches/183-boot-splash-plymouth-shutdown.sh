#!/usr/bin/env bash
# Hexciri fork patch 183: Omarchy 4.6 Plymouth shutdown splash.
#
# Upstream 4.6.0 (v4.6.0) draws the shutdown/reboot screen with Plymouth:
# the plymouth package, the hexciri theme (default/plymouth/), the
# shutdown units (plymouth-{reboot,poweroff,halt,kexec}.service plus the
# hexciri-shutdown-splash hold service and its drop-ins), and the themed
# shutdown icon (/var/lib/hexciri/login/shutdown.png, rendered from the
# theme accent, falling back to the packaged shutdown.png). The handoff
# (default/splash/shutdown-handoff) switches to a KD_GRAPHICS VT and waits
# for DRM master release so the screen never flashes black.
#
# What it does:
#   * Stages the Plymouth theme under FORK_OUT/default/plymouth/ (placed
#     wholesale to /usr/share/hexciri/default/plymouth/ by the installer,
#     then copied to /usr/share/plymouth/themes/hexciri/ by the provision
#     step below): hexciri.plymouth, hexciri.script, and the PNGs. The
#     script shows the themed shutdown icon on black in shutdown/reboot
#     mode and the logo + password dialog + progress bar in boot/resume
#     modes (boot itself stays the dracut splash, patch 181; Plymouth's
#     boot splash is masked per-boot, see below).
#   * The PNGs: logo.png is the Hexciri wordmark in white on transparent
#     (upstream's is the Omarchy wordmark and is not shipped); shutdown.png
#     is the 3840x2160 fallback, the same wordmark at themed-icon size on
#     black, so themed and fallback align identically; lock/entry/bullet/
#     progress_box/progress_bar are upstream's generic chrome, verbatim.
#   * Bins (placed wholesale to /usr/share/hexciri/bin/):
#     hexciri-theme-set-splash-icon (the shutdown-icon renderer: the
#     Hexciri wordmark shaded into the same five bands as the login
#     screen's Logo.qml, pure Python, no deps).
#   * System files, placed by install.sh place_staged_system_file:
#     /etc/plymouth/plymouthd.conf (Theme=hexciri),
#     /etc/systemd/system/hexciri-shutdown-splash.service (oneshot,
#     RemainAfterExit, ExecStop runs `shutdown-handoff wait`),
#     /etc/systemd/system/plymouth-{reboot,poweroff,halt,kexec}.service
#     (full overrides: handoff in ExecStartPre, plymouthd
#     --mode=reboot|shutdown --attach-to-session --tty=/dev/tty63),
#     and the drop-ins greetd.service.d/20-, user@.service.d/30- and
#     session-.scope.d/10-hexciri-shutdown-splash.conf (Wants+Before).
#   * The shutdown-icon publish (patch 179 staged the writer and the
#     caller but not the icon): hexciri-theme-set-splash-colors gains
#     publish_shutdown_icon (renders via hexciri-theme-set-splash-icon
#     and publishes beside the login colors), and hexciri-theme-set-splash
#     gains the SHUTDOWN_ICON check, so a missing icon re-triggers the
#     privileged write on the next theme change.
#   * install.sh edits: plymouth joins CORE_PKGS (fresh installs);
#     plymouth leaves the banned-subset list; the staged files are
#     placed; and a provision step inside the fork+placement guard (so
#     it runs on a patch-only `hexciri update`, where system
#     provisioning is skipped) installs plymouth if missing, copies
#     the theme to /usr/share/plymouth/themes/hexciri/, renders the
#     shutdown icon once, and runs the hash-gated initramfs sync.
#   * The dracut module 181 staged but never installed: its four files
#     are placed here too (nothing in install.sh ever copied
#     FORK_OUT/usr/lib/dracut/ to the live system), and the start hook
#     gains the plymouth-start mask upstream's run_hook does: the
#     plymouth package wants plymouth-start.service from sysinit.target,
#     and without the per-boot mask plymouthd --mode=boot would start in
#     the real root and fight the dracut splash (181) for DRM. The mask
#     is per-boot (/run moves into the real root), never persistent, so
#     the shutdown units are unaffected. The module edit changes the
#     sync hash, so the provision step's sync rebuilds the image.
#
# Not ported / left alone (deliberately):
#   * omarchy-theme-set-splash and omarchy-update-boot-splash: the first
#     is patch 179's hexciri-theme-set-splash (extended here); the second
#     rebuilds mkinitcpio images, and Hexciri runs dracut (181's
#     hexciri-boot-sync-dracut is the equivalent).
#   * The ESP splash credential (omarchy-theme-set-splash-colors writes
#     one): Hexciri boots kernel+initramfs entries, not UKIs, so
#     systemd-stub never hands the initramfs one (patch 181).
#   * No persistent mask of plymouth-start.service and no change to
#     plymouth-quit: upstream masks per-boot only, and quit is a no-op
#     when plymouthd never started at boot.
#
# Standalone: bash v2/patches/183-boot-splash-plymouth-shutdown.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file with different content dies rather
#   than clobbering it.
#
# Generated by ~/workspace/plymouth-shutdown-work/gen183.py from upstream
# Omarchy 4.6.0; do not hand-edit the file contents below, regenerate.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "183-boot-splash-plymouth-shutdown.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }
fork_detail() {
  : >> "${FORK_LOG:-/tmp/hexciri-install-fork.log}" 2>/dev/null || true
  printf '[hexciri] %s\n' "$1" >> "${FORK_LOG:-/tmp/hexciri-install-fork.log}" 2>/dev/null || true
  if [[ "${HEXCIRI_INSTALL_VERBOSE:-0}" == "1" || "${HEXCIRI_UPDATE_VERBOSE:-0}" == "1" ]]; then
    printf '[hexciri] %s\n' "$1"
  fi
}
CHANGED=0

# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}
# Same, but stdin is base64 (for the PNGs): decode, then compare/move
# exactly like install_new_file.
install_new_binary() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  base64 -d > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}

# --- Plymouth shutdown splash, renamed omarchy -> hexciri ---

install_new_file "default/splash/shutdown-handoff" 755 <<'HEXCIRI_EOF_183_DEFAULT_SPLASH_SHUTDOWN_HANDOFF'
#!/bin/bash
# Hands the displays from a running graphical compositor to Plymouth on
# shutdown without a black flash.
#
# Stopping a compositor while it still holds DRM master makes it tear down its
# CRTCs (blanking the screen and forcing a ~1 s modeset when Plymouth starts).
# Instead:
#   - plymouth-{reboot,poweroff,halt,kexec}.service start at the beginning of
#     shutdown and run this script in ExecStartPre to switch to /dev/tty63 in
#     KD_GRAPHICS mode and wait until logind has dropped the compositor's DRM
#     master while the compositor is still alive (keeping the CRTCs lit on the
#     shutdown cover frame).
#   - hexciri-shutdown-splash.service runs `shutdown-handoff wait` in ExecStop,
#     holding graphical sessions and the display manager open until Plymouth
#     has finished showing the splash and answered `--ping`.

set -uo pipefail

dri=/dev/dri
drm_sysfs=/sys/class/drm
handoff_tty=/dev/tty63
handoff_vt=63
wait_timeout=4
wait_interval=0.02

# Returns /dev/dri/cardN paths that have a connected output in sysfs, or all
# existing /dev/dri/card* nodes if sysfs has no connected entries.
connected_cards() {
  local status card name
  local -A seen=()
  local found=0

  for status in "$drm_sysfs"/card*-*/status; do
    [[ -r $status ]] || continue
    [[ $(<"$status") == "connected" ]] || continue
    name=${status#"$drm_sysfs"/}
    name=${name%%-*}
    card="$dri/$name"
    if [[ -e $card && -z ${seen[$card]:-} ]]; then
      seen[$card]=1
      printf '%s\n' "$card"
      found=1
    fi
  done

  if (( !found )); then
    for card in "$dri"/card*; do
      [[ -e $card ]] || continue
      printf '%s\n' "$card"
    done
  fi
}

# Switches to a KD_GRAPHICS VT so logind revokes the active compositor's DRM
# master without disabling its CRTCs or letting fbcon paint over the screen.
# logind watches tty0/active asynchronously rather than holding VT_PROCESS, so
# VT_WAITACTIVE can return before logind drops DRM master; poll briefly until
# DRM master can be acquired and released cleanly.
handoff_displays() {
  local -a cards=()
  mapfile -t cards < <(connected_cards)

  python3 -I - "$handoff_tty" "$handoff_vt" "${cards[@]}" <<'EOF'
import errno
import fcntl
import os
import signal
import sys
import time

KDSETMODE = 0x4B3A
KD_GRAPHICS = 1
VT_ACTIVATE = 0x5606
VT_WAITACTIVE = 0x5607
DRM_IOCTL_SET_MASTER = 0x641E
DRM_IOCTL_DROP_MASTER = 0x641F

tty_path = sys.argv[1]
vt_num = int(sys.argv[2])
cards = sys.argv[3:]

# Never block shutdown if a compositor holds VT_PROCESS or DRM master.
signal.signal(signal.SIGALRM, lambda *_: sys.exit(0))
signal.alarm(2)

try:
    tty_fd = os.open(tty_path, os.O_RDWR | os.O_NOCTTY)
except OSError:
    sys.exit(0)

try:
    try:
        fcntl.ioctl(tty_fd, KDSETMODE, KD_GRAPHICS)
    except OSError:
        pass
    try:
        fcntl.ioctl(tty_fd, VT_ACTIVATE, vt_num)
        fcntl.ioctl(tty_fd, VT_WAITACTIVE, vt_num)
    except OSError:
        pass
finally:
    os.close(tty_fd)

deadline = time.monotonic() + 1.0
for card in cards:
    try:
        fd = os.open(card, os.O_RDWR | os.O_CLOEXEC)
    except OSError:
        continue
    try:
        while True:
            try:
                fcntl.ioctl(fd, DRM_IOCTL_SET_MASTER)
                break
            except OSError as err:
                if err.errno not in (errno.EBUSY, errno.EINVAL, errno.EACCES, errno.EPERM):
                    break
                if time.monotonic() >= deadline:
                    break
                time.sleep(0.01)
    finally:
        try:
            fcntl.ioctl(fd, DRM_IOCTL_DROP_MASTER)
        except OSError:
            pass
        os.close(fd)
EOF
}

# Waits until any active or queued plymouth shutdown unit finishes starting
# (including ExecStartPost show-splash and --ping). Returns immediately when no
# Plymouth shutdown unit is starting (e.g. manual stop, soft-reboot, or
# plymouth.enable=0). Bounded polling is used because systemctl has no CLI
# primitive to block on an already-queued start job from another unit's ExecStop.
wait_for_plymouth() {
  local -a units=(
    plymouth-reboot.service
    plymouth-poweroff.service
    plymouth-halt.service
    plymouth-kexec.service
  )
  local deadline=$((SECONDS + wait_timeout))
  local line pending

  while :; do
    pending=0
    while IFS= read -r line; do
      case $line in
        ActiveState=activating | Job=?*)
          pending=1
          break
          ;;
      esac
    done < <(systemctl show -p ActiveState -p Job "${units[@]}" 2>/dev/null || true)

    (( pending == 0 || SECONDS >= deadline )) && return 0
    sleep "$wait_interval"
  done
}

# Sourced by shutdown-handoff-test.sh for the functions above.
[[ ${BASH_SOURCE[0]} == "$0" ]] || return 0

case ${1:-handoff} in
  handoff) handoff_displays ;;
  wait) wait_for_plymouth ;;
  *)
    echo "Usage: $0 [handoff|wait]" >&2
    exit 2
    ;;
esac
HEXCIRI_EOF_183_DEFAULT_SPLASH_SHUTDOWN_HANDOFF

install_new_file "default/plymouth/hexciri.plymouth" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_HEXCIRI_PLYMOUTH'
[Plymouth Theme]
Name=Hexciri
Description=Hexciri splash screen.
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/hexciri
ScriptFile=/usr/share/plymouth/themes/hexciri/hexciri.script
ConsoleLogBackgroundColor=0x1a1b26
MonospaceFont=Cantarell 11
Font=Cantarell 11
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_HEXCIRI_PLYMOUTH

install_new_file "default/plymouth/hexciri.script" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_HEXCIRI_SCRIPT'
# Hexciri Plymouth Theme Script

Window.SetBackgroundTopColor(0.101, 0.105, 0.149);
Window.SetBackgroundBottomColor(0.101, 0.105, 0.149);

# Shutdown and reboot show the theme's shutdown.png rendered by
# hexciri-theme-set-splash-icon, falling back to the packaged shutdown.png on
# black. Everything else (boot, resume, updates) shows logo.png centered on its
# background color.
global.shutting_down = (Plymouth.GetMode() == "shutdown" || Plymouth.GetMode() == "reboot");

if (global.shutting_down) {
  # ImageDir is /usr/share/plymouth/themes/hexciri (five levels below /).
  shutdown.image = Image("../../../../../var/lib/hexciri/login/shutdown.png");
  if (!shutdown.image) shutdown.image = Image("shutdown.png");
  if (!shutdown.image) global.shutting_down = 0;
}

logo.image = Image("logo.png");
logo.sprite = Sprite(logo.image);
logo.sprite.SetOpacity(1);

if (global.shutting_down) {
  Window.SetBackgroundTopColor(0, 0, 0);
  Window.SetBackgroundBottomColor(0, 0, 0);
  logo.sprite.SetOpacity(0);
  shutdown.sprite = Sprite();
  shutdown.sprite.SetZ(-10);
}

# Use these to adjust the progress bar timing
global.fake_progress_limit = 0.9;  # Target percentage for fake progress (0.0 to 1.0)
global.fake_progress_duration = 4.0;  # Duration in seconds to reach limit

# Progress bar animation variables
global.animation_frame = 0;
global.fake_progress = 0.0;
global.real_progress = 0.0;
global.fake_progress_active = 0;
global.fake_progress_start_time = 0.0;  # Track when fake progress started
global.password_shown = 0;  # Track if password dialog has been shown
global.max_progress = 0.0;  # Track the maximum progress reached to prevent backwards movement

# Window size the sprites were last laid out for
global.layout_width = 0;
global.layout_height = 0;

fun refresh_callback() {
  # Displays can show up after this script ran, e.g. a Thunderbolt monitor
  # whose DisplayPort tunnel comes up after plymouthd started. The window
  # grows to the largest display, so re-center everything when it changes.
  if (Window.GetWidth() != global.layout_width || Window.GetHeight() != global.layout_height) {
    layout();
  }

  global.animation_frame++;

  # Animate fake progress to limit over time with easing
  if (global.fake_progress_active == 1) {
    # Calculate elapsed time since start
    elapsed_time = global.animation_frame / 50.0;  # Convert frames to seconds (50 FPS)

    # Calculate linear progress ratio (0 to 1) based on time
    time_ratio = elapsed_time / global.fake_progress_duration;
    if (time_ratio > 1.0) time_ratio = 1.0;

    # Apply easing curve: ease-out quadratic
    # Formula: 1 - (1 - x)^2
    eased_ratio = 1 - ((1 - time_ratio) * (1 - time_ratio));

    # Calculate fake progress based on eased ratio
    global.fake_progress = eased_ratio * global.fake_progress_limit;

    # Update progress bar with fake progress
    update_progress_bar(global.fake_progress);
  }
}

Plymouth.SetRefreshFunction(refresh_callback);

#----------------------------------------- Helper Functions --------------------------------

fun update_progress_bar(progress) {
  # Only update if progress is moving forward
  if (progress > global.max_progress) {
    global.max_progress = progress;

    width = Math.Int(progress_bar.original_image.GetWidth() * progress);
    if (width < 1) width = 1;  # Ensure minimum width of 1 pixel

    progress_bar.image = progress_bar.original_image.Scale(width, progress_bar.original_image.GetHeight());
    progress_bar.sprite.SetImage(progress_bar.image);
  }
}

fun show_progress_bar() {
  progress_box.sprite.SetOpacity(1);
  progress_bar.sprite.SetOpacity(1);
}

fun hide_progress_bar() {
  progress_box.sprite.SetOpacity(0);
  progress_bar.sprite.SetOpacity(0);
}

fun show_password_dialog() {
  lock.sprite.SetOpacity(1);
  entry.sprite.SetOpacity(1);
}

fun hide_password_dialog() {
  lock.sprite.SetOpacity(0);
  entry.sprite.SetOpacity(0);

  for (index = 0; bullet.sprites[index]; index++) {
    bullet.sprites[index].SetOpacity(0);
  }
}

fun start_fake_progress() {
  global.fake_progress_active = 1;

  # Reset fake progress
  global.animation_frame = 0;
  global.max_progress = 0.0;
  global.fake_progress = 0.0;
  global.fake_progress_start_time = 0.0;
}

fun stop_fake_progress() {
  global.fake_progress_active = 0;
}

#----------------------------------------- Dialogue --------------------------------

lock.image = Image("lock.png");
entry.image = Image("entry.png");
bullet.image = Image("bullet.png");

entry.sprite = Sprite(entry.image);
entry.sprite.SetOpacity(0);

# Scale lock to be slightly shorter than entry field height
# Original lock is 84x96, entry height determines scale
lock.height = entry.image.GetHeight() * 0.8;
lock.width = 84 * (lock.height / 96);

lock.sprite = Sprite(lock.image.Scale(lock.width, lock.height));
lock.sprite.SetOpacity(0);

# Bullet array
bullet.sprites = [];

fun position_bullet(index) {
  bullet.sprites[index].SetPosition(entry.x + 20 + index * (7 + 5), entry.y + entry.image.GetHeight() / 2 - 3.5, 10002);
}

fun display_normal_callback() {
  hide_password_dialog();

  # Get current mode
  mode = Plymouth.GetMode();

  # Only show progress bar for boot and resume modes
  if ((mode == "boot" || mode == "resume") && global.password_shown == 1) {
    show_progress_bar();
    start_fake_progress();
  }
}

fun display_password_callback(prompt, bullets) {
  global.password_shown = 1;  # Mark that password dialog has been shown

  # Stop fake progress when password dialog appears
  stop_fake_progress();
  hide_progress_bar();
  show_password_dialog();

  # Clear all bullets first
  for (index = 0; bullet.sprites[index]; index++) {
    bullet.sprites[index].SetOpacity(0);
  }

  # Create and show bullets for current password (max 21)
  max_bullets = 21;
  bullets_to_show = bullets;
  if (bullets_to_show > max_bullets) {
    bullets_to_show = max_bullets;
  }

  for (index = 0; index < bullets_to_show; index++) {
    if (!bullet.sprites[index]) {
      # Scale bullet image to 7x7 pixels
      bullet.sprites[index] = Sprite(bullet.image.Scale(7, 7));
      position_bullet(index);
    }

    bullet.sprites[index].SetOpacity(1);
  }
}

Plymouth.SetDisplayNormalFunction(display_normal_callback);
Plymouth.SetDisplayPasswordFunction(display_password_callback);

#----------------------------------------- Progress Bar --------------------------------

progress_box.image = Image("progress_box.png");
progress_box.sprite = Sprite(progress_box.image);
progress_box.sprite.SetOpacity(0);

progress_bar.original_image = Image("progress_bar.png");
progress_bar.sprite = Sprite();
progress_bar.image = progress_bar.original_image.Scale(1, progress_bar.original_image.GetHeight());
progress_bar.sprite.SetOpacity(0);

fun progress_callback(duration, progress) {
  # Track when fake progress starts
  # Needed because duration and progress freeze during drive decryption
  if (global.fake_progress_start_time == 0.0) {
    global.fake_progress_start_time = duration;
  }

  global.real_progress = progress;

  # Use real progress once its unfrozen and exceeds fake progress
  if (duration > global.fake_progress_start_time && progress > global.fake_progress) {
    stop_fake_progress();
    update_progress_bar(progress);
  }
}

Plymouth.SetBootProgressFunction(progress_callback);

fun quit_callback() {
  update_progress_bar(1.0);
}

Plymouth.SetQuitFunction(quit_callback);

#----------------------------------------- Layout --------------------------------

# Center the logo, dialogue and progress bar for the current window size
fun layout() {
  global.layout_width = Window.GetWidth();
  global.layout_height = Window.GetHeight();

  if (global.shutting_down) {
    # Center at native size so pixel art stays crisp; only a window larger than
    # a 4K reference canvas scales the icon up, by the smallest whole factor
    # that covers it. Using the same 3840x2160 reference for both the 456x72
    # themed icon and the 3840x2160 fallback keeps sizing and alignment
    # identical in either case.
    scale = Math.Max(global.layout_width / 3840, global.layout_height / 2160);
    if (scale <= 1) scale = 1;
    else if (scale > Math.Int(scale)) scale = Math.Int(scale) + 1;
    shutdown.width = shutdown.image.GetWidth() * scale;
    shutdown.height = shutdown.image.GetHeight() * scale;
    if (scale == 1) shutdown.sprite.SetImage(shutdown.image);
    else shutdown.sprite.SetImage(shutdown.image.Scale(shutdown.width, shutdown.height));
    shutdown.sprite.SetX(global.layout_width / 2 - shutdown.width / 2);
    shutdown.sprite.SetY(global.layout_height / 2 - shutdown.height / 2);
  }

  logo.sprite.SetX(global.layout_width / 2 - logo.image.GetWidth() / 2);
  logo.sprite.SetY(global.layout_height / 2 - logo.image.GetHeight() / 2);

  entry.x = global.layout_width / 2 - entry.image.GetWidth() / 2;
  entry.y = logo.sprite.GetY() + logo.image.GetHeight() + 40;
  entry.sprite.SetPosition(entry.x, entry.y, 10001);

  lock.x = entry.x - lock.width - 15;
  lock.y = entry.y + entry.image.GetHeight() / 2 - lock.height / 2;
  lock.sprite.SetPosition(lock.x, lock.y, 10001);

  for (index = 0; bullet.sprites[index]; index++) {
    position_bullet(index);
  }

  progress_box.x = global.layout_width / 2 - progress_box.image.GetWidth() / 2;
  progress_box.y = entry.y + entry.image.GetHeight() / 2 - progress_box.image.GetHeight() / 2;
  progress_box.sprite.SetPosition(progress_box.x, progress_box.y, 0);

  progress_bar.x = global.layout_width / 2 - progress_bar.original_image.GetWidth() / 2;
  progress_bar.y = progress_box.y + (progress_box.image.GetHeight() - progress_bar.original_image.GetHeight()) / 2;
  progress_bar.sprite.SetPosition(progress_bar.x, progress_bar.y, 1);
}

layout();

#----------------------------------------- Message --------------------------------

message_sprite = Sprite();
message_sprite.SetPosition(10, 10, 10000);

fun display_message_callback(text) {
  message = Image.Text(text, 1, 1, 1);
  message_sprite.SetImage(message);
  message_sprite.SetOpacity(1);
}

fun hide_message_callback(text) {
  message_sprite.SetOpacity(0);
}

Plymouth.SetDisplayMessageFunction(display_message_callback);
Plymouth.SetHideMessageFunction(hide_message_callback);
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_HEXCIRI_SCRIPT

install_new_binary "default/plymouth/logo.png" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_LOGO_PNG'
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
qZVTYcBegQAAAABJRU5ErkJggg==
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_LOGO_PNG

install_new_binary "default/plymouth/shutdown.png" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_SHUTDOWN_PNG'
iVBORw0KGgoAAAANSUhEUgAADwAAAAhwCAIAAAAf3FwlAABiJ0lEQVR42uzBAQEAAACAkP6v7ggK
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACA2YMDAQAAAAAg
/9dGUFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV
VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVWHXjo2k
iIEwjOZHMngkcUHgEgcuRQZXREAQOGNCLaW51nT/eq/W3hm1pLE+AAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgH/49fvHy9/OZ33Uz86eecZS126G7jsAAAAA
AAAAAABwEUCTdMZS126G7jsAAAAAAAAAAABwEUCTdMZS126G7jsAAAAAAAAAAABwEUCTdMZS126G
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
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB+7MGBAAAAAACQ
/2sjqKqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqrQHhwQA
AAAAgv6/doYFAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAF4BSTbYQWhbCScAAAAASUVORK5CYII=
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_SHUTDOWN_PNG

install_new_binary "default/plymouth/lock.png" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_LOCK_PNG'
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
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_LOCK_PNG

install_new_binary "default/plymouth/entry.png" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_ENTRY_PNG'
iVBORw0KGgoAAAANSUhEUgAAAR4AAAAwEAYAAACXiMlnAAAAIGNIUk0AAHomAACAhAAA+gAAAIDo
AAB1MAAA6mAAADqYAAAXcJy6UTwAAAAGYktHRP///////wlY99wAAAAHdElNRQfpBwQUKRiM2Ke8
AAABlklEQVR42u3Yr0qDUQDG4U/5YKx7EbbB5hRhis0LkHWTsIHZbnI2ERRMdovVNrYV/8Luwy5r
ppWJIDr54OV54jknvPHHWTk/uDi7P13fbmw27zq7x4cFAECI6dNbdzK6vC3noVPbql3X2/2jqocB
ACxLo2j2OkVRlIsXs8dZ7+P56qbqgQAAv7X4kVN+93D/ZOd1be9ko+rBAAA/9TAYt96Hg5fF89Wq
hwEA/DfBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwA
QDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzB
AwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDEEzwAQDzBAwDE
EzwAQDzBAwDEEzwAQLzyu4uHwbj1Phy8VD0QAOCvvgRPbat2XW/3j6oeBgCwLOX06a07GV3eNopm
r1P1GgCAJZp3zieWhDSFUSI19wAAACV0RVh0ZGF0ZTpjcmVhdGUAMjAyNS0wNy0wNFQyMDo0MToy
NCswMDowMNEFqYEAAAAldEVYdGRhdGU6bW9kaWZ5ADIwMjUtMDctMDRUMjA6NDE6MjQrMDA6MDCg
WBE9AAAAKHRFWHRkYXRlOnRpbWVzdGFtcAAyMDI1LTA3LTA0VDIwOjQxOjI0KzAwOjAw900w4gAA
AABJRU5ErkJggg==
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_ENTRY_PNG

install_new_binary "default/plymouth/bullet.png" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_BULLET_PNG'
iVBORw0KGgoAAAANSUhEUgAAAA4AAAAOCAYAAAAfSC3RAAAABHNCSVQICAgIfAhkiAAAANxJREFU
KJGdkjGOggAQRf8fpAIvYK2JNQ0NCRdwL7DxAFQchsoDbLiAXsDExsbaRGsuwFoh/C0UY3Q14K8m
k3nzmk/cZbM7jaqaKaUvAOPr+ihy6TrKosAr2lu2w3r7+y3aAtAQ/4Yl1SRx6Oc38ALx5/7Ri4jS
PA79nJvdaXQ+c//a9GweDDS1qmbaHQIADauaqVGadYeuTmlmACZ9QQBj+wACABqAwwfgwUSu+lIi
V+Y6ygCW3TGWrqPMosArqCYBoE4yNUkUeIUBQBz6OaX5ezPLtjXAQ8X6lPwPmFteL8JSYPMAAAAA
SUVORK5CYII=
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_BULLET_PNG

install_new_binary "default/plymouth/progress_box.png" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_PROGRESS_BOX_PNG'
iVBORw0KGgoAAAANSUhEUgAAASwAAAAKAQMAAAA0MfGpAAAAIGNIUk0AAHomAACAhAAA+gAAAIDo
AAB1MAAA6mAAADqYAAAXcJy6UTwAAAAGUExURSkuQv///8qWyvAAAAABYktHRAH/Ai3eAAAAB3RJ
TUUH6QcEFy0fdJZJQgAAAA1JREFUGNNjYBgFAw8AAYYAASpFXpwAAAAldEVYdGRhdGU6Y3JlYXRl
ADIwMjUtMDctMDRUMjM6NDU6MzErMDA6MDD7tkoMAAAAJXRFWHRkYXRlOm1vZGlmeQAyMDI1LTA3
LTA0VDIzOjQ1OjMxKzAwOjAwiuvysAAAACh0RVh0ZGF0ZTp0aW1lc3RhbXAAMjAyNS0wNy0wNFQy
Mzo0NTozMSswMDowMN3+028AAAAASUVORK5CYII=
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_PROGRESS_BOX_PNG

install_new_binary "default/plymouth/progress_bar.png" 644 <<'HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_PROGRESS_BAR_PNG'
iVBORw0KGgoAAAANSUhEUgAAASwAAAAKAQMAAAA0MfGpAAAAIGNIUk0AAHomAACAhAAA+gAAAIDo
AAB1MAAA6mAAADqYAAAXcJy6UTwAAAAGUExURamx1v///7VSGBoAAAABYktHRAH/Ai3eAAAAB3RJ
TUUH6QcEFy0htfdU6QAAAA1JREFUGNNjYBgFAw8AAYYAASpFXpwAAAAldEVYdGRhdGU6Y3JlYXRl
ADIwMjUtMDctMDRUMjM6NDU6MzMrMDA6MDBsKVslAAAAJXRFWHRkYXRlOm1vZGlmeQAyMDI1LTA3
LTA0VDIzOjQ1OjMzKzAwOjAwHXTjmQAAACh0RVh0ZGF0ZTp0aW1lc3RhbXAAMjAyNS0wNy0wNFQy
Mzo0NTozMyswMDowMEphwkYAAAAASUVORK5CYII=
HEXCIRI_EOF_183_DEFAULT_PLYMOUTH_PROGRESS_BAR_PNG

install_new_file "bin/hexciri-theme-set-splash-icon" 755 <<'HEXCIRI_EOF_183_BIN_HEXCIRI_THEME_SET_SPLASH_ICON'
#!/usr/bin/python3 -I

# hexciri:summary=Render the themed Hexciri shutdown icon PNG
# hexciri:args=<accent> <output>
# hexciri:hidden=true

# Port of the upstream shutdown-icon renderer (Omarchy 4.6.0): the same
# pure-Python PNG writer and five-band shading, but the mark is the Hexciri
# wordmark (Devi's block art, logo.txt / default/splash/ui/Logo.qml) instead
# of upstream's 15x15 Omarchy mark. Same band curve as Logo.qml, so the
# login screen and the shutdown splash show the same mark in the same
# shades. Characters: full, lower/upper/left/right half block.
import colorsys
import re
import struct
import sys
import zlib

ROWS = (
    ' ▄  █ ▄███▄      ▄  ▄█▄    ▄█ █▄▄▄▄ ▄█',
    '█   █ █▀   ▀ ▀▄   █ █▀ ▀▄  ██ █  ▄▀ ██',
    '██▀▀█ ██▄▄     █ ▀  █   ▀  ██ █▀▀▌  ██',
    '█   █ █▄   ▄▀ ▄ █   █▄  ▄▀ ▐█ █  █  ▐█',
    '   █  ▀███▀  █   ▀▄ ▀███▀   ▐   █    ▐',
    '  ▀           ▀                ▀',
)
BAND_FOR_ROW = (0, 1, 2, 2, 3, 4)
BLOCK_SIZE = 12


def shade_bands(accent_hex: str) -> list[bytes]:
  r = int(accent_hex[0:2], 16) / 255.0
  g = int(accent_hex[2:4], 16) / 255.0
  b = int(accent_hex[4:6], 16) / 255.0
  h, l, s = colorsys.rgb_to_hls(r, g, b)

  # Clamp the midpoint lightness and floor the shadow bands so very dark or very
  # light accents keep all five steps crisp and legible against black.
  mid = max(0.45, min(0.72, l))
  lightnesses = (
      min(0.92, mid + (1.0 - mid) * 0.62),
      min(0.84, mid + (1.0 - mid) * 0.30),
      mid,
      max(0.28, mid * 0.66),
      max(0.18, mid * 0.38),
  )
  saturations = (s, s, s, s * 0.65, s * 0.50)

  bands = []
  for li, si in zip(lightnesses, saturations):
    rr, gg, bb = colorsys.hls_to_rgb(h, li, si)
    bands.append(bytes((round(rr * 255), round(gg * 255), round(bb * 255))))
  return bands


def png_chunk(tag: bytes, data: bytes) -> bytes:
  return (
      struct.pack(">I", len(data))
      + tag
      + data
      + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
  )


def cell_fills(ch: str):
  """(x0, y0, x1, y1) pixel rect inside a BLOCK_SIZE cell, or None."""
  b = BLOCK_SIZE
  h = b // 2
  return {
      "\u2588": (0, 0, b, b),
      "\u2584": (0, h, b, b),
      "\u2580": (0, 0, b, h),
      "\u258c": (0, 0, h, b),
      "\u2590": (h, 0, b, b),
      " ": None,
  }.get(ch, (0, 0, b, b))


def render_png(accent_hex: str) -> bytes:
  bands = shade_bands(accent_hex)
  width = max(len(row) for row in ROWS)
  size_w, size_h = width * BLOCK_SIZE, len(ROWS) * BLOCK_SIZE
  black = b"\x00\x00\x00"
  rows = []
  for row_index, pattern in enumerate(ROWS):
    color = bands[BAND_FOR_ROW[row_index]]
    pattern = pattern.ljust(width)
    for py in range(BLOCK_SIZE):
      scanline = b""
      for ch in pattern:
        fill = cell_fills(ch)
        if fill is None:
          scanline += black * BLOCK_SIZE
          continue
        x0, y0, x1, y1 = fill
        if y0 <= py < y1:
          scanline += color * (x1 - x0) + black * (BLOCK_SIZE - (x1 - x0))
        else:
          scanline += black * BLOCK_SIZE
      rows.append(b"\x00" + scanline)

  ihdr = struct.pack(">IIBBBBB", size_w, size_h, 8, 2, 0, 0, 0)
  return (
      b"\x89PNG\r\n\x1a\n"
      + png_chunk(b"IHDR", ihdr)
      + png_chunk(b"IDAT", zlib.compress(b"".join(rows), 9))
      + png_chunk(b"IEND", b"")
  )


def main() -> int:
  if len(sys.argv) != 3:
    print("Usage: hexciri-theme-set-splash-icon <accent> <output>", file=sys.stderr)
    return 1

  accent_hex = sys.argv[1].lstrip("#").lower()
  output_path = sys.argv[2]

  if not re.fullmatch(r"[0-9a-f]{6}", accent_hex):
    print(
        f"hexciri-theme-set-splash-icon: expected six hex digits, got '{sys.argv[1]}'",
        file=sys.stderr,
    )
    return 1

  with open(output_path, "wb") as fh:
    fh.write(render_png(accent_hex))
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
HEXCIRI_EOF_183_BIN_HEXCIRI_THEME_SET_SPLASH_ICON

install_new_file "etc/plymouth/plymouthd.conf" 644 <<'HEXCIRI_EOF_183_ETC_PLYMOUTH_PLYMOUTHD_CONF'
[Daemon]
Theme=hexciri
HEXCIRI_EOF_183_ETC_PLYMOUTH_PLYMOUTHD_CONF

install_new_file "etc/systemd/system/hexciri-shutdown-splash.service" 644 <<'HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_HEXCIRI_SHUTDOWN_SPLASH_SERVICE'
# Holds graphical sessions and the display manager open on shutdown until
# Plymouth has taken over the displays with shutdown.png. Stopping a compositor
# while it still holds DRM master makes it turn CRTCs off, causing a black flash
# while Plymouth waits and retrains the panel. Keeping the compositor alive
# until plymouth-{reboot,poweroff,halt,kexec} finishes lets
# default/splash/shutdown-handoff switch to a KD_GRAPHICS VT (revoking the
# compositor's DRM master without disabling the CRTC) and lets Plymouth scan out
# over the active display before the compositor exits.
#
# Deliberately has no ordering dependency on plymouth-*.service: in systemd,
# any Before=/After= between a stopping unit and a starting unit forces the stop
# to finish first, which would invert the handoff. Instead, ExecStop waits for
# any active plymouth-*.service start job to complete.
[Unit]
Description=Keep graphical sessions alive until Plymouth takes over on shutdown

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStop=/usr/share/hexciri/default/splash/shutdown-handoff wait
TimeoutStopSec=5s
SyslogIdentifier=hexciri-shutdown-splash
HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_HEXCIRI_SHUTDOWN_SPLASH_SERVICE

install_new_file "etc/systemd/system/plymouth-reboot.service" 644 <<'HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_PLYMOUTH_REBOOT_SERVICE'
# Full unit override rather than a drop-in: systemd does not allow clearing
# After= in a drop-in (systemd.unit(5)). Removing getty@tty1.service and
# display-manager.service lets Plymouth start at the beginning of shutdown while
# the compositor is still alive, take DRM master via a KD_GRAPHICS VT switch
# (default/splash/shutdown-handoff), and scan out shutdown.png before
# hexciri-shutdown-splash.service releases sessions to exit.
[Unit]
Description=Show Plymouth Reboot Screen
After=plymouth-start.service
Before=systemd-reboot.service
DefaultDependencies=no
ConditionKernelCommandLine=!plymouth.enable=0
ConditionVirtualization=!container

[Service]
TimeoutStartSec=5s
ExecStartPre=-/usr/share/hexciri/default/splash/shutdown-handoff
ExecStart=/usr/bin/plymouthd --mode=reboot --attach-to-session --tty=/dev/tty63
ExecStartPost=-/usr/bin/plymouth show-splash
ExecStartPost=-/usr/bin/plymouth --ping
Type=forking
RemainAfterExit=yes
HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_PLYMOUTH_REBOOT_SERVICE

install_new_file "etc/systemd/system/plymouth-poweroff.service" 644 <<'HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_PLYMOUTH_POWEROFF_SERVICE'
# Full unit override rather than a drop-in: systemd does not allow clearing
# After= in a drop-in (systemd.unit(5)). Removing getty@tty1.service and
# display-manager.service lets Plymouth start at the beginning of shutdown while
# the compositor is still alive, take DRM master via a KD_GRAPHICS VT switch
# (default/splash/shutdown-handoff), and scan out shutdown.png before
# hexciri-shutdown-splash.service releases sessions to exit.
[Unit]
Description=Show Plymouth Power Off Screen
After=plymouth-start.service
Before=systemd-poweroff.service
DefaultDependencies=no
ConditionKernelCommandLine=!plymouth.enable=0
ConditionVirtualization=!container

[Service]
TimeoutStartSec=5s
ExecStartPre=-/usr/share/hexciri/default/splash/shutdown-handoff
ExecStart=/usr/bin/plymouthd --mode=shutdown --attach-to-session --tty=/dev/tty63
ExecStartPost=-/usr/bin/plymouth show-splash
ExecStartPost=-/usr/bin/plymouth --ping
Type=forking
RemainAfterExit=yes
HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_PLYMOUTH_POWEROFF_SERVICE

install_new_file "etc/systemd/system/plymouth-halt.service" 644 <<'HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_PLYMOUTH_HALT_SERVICE'
# Full unit override rather than a drop-in: systemd does not allow clearing
# After= in a drop-in (systemd.unit(5)). Removing getty@tty1.service and
# display-manager.service lets Plymouth start at the beginning of shutdown while
# the compositor is still alive, take DRM master via a KD_GRAPHICS VT switch
# (default/splash/shutdown-handoff), and scan out shutdown.png before
# hexciri-shutdown-splash.service releases sessions to exit.
[Unit]
Description=Show Plymouth Halt Screen
After=plymouth-start.service
Before=systemd-halt.service
DefaultDependencies=no
ConditionKernelCommandLine=!plymouth.enable=0
ConditionVirtualization=!container

[Service]
TimeoutStartSec=5s
ExecStartPre=-/usr/share/hexciri/default/splash/shutdown-handoff
ExecStart=/usr/bin/plymouthd --mode=shutdown --attach-to-session --tty=/dev/tty63
ExecStartPost=-/usr/bin/plymouth show-splash
ExecStartPost=-/usr/bin/plymouth --ping
Type=forking
RemainAfterExit=yes
HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_PLYMOUTH_HALT_SERVICE

install_new_file "etc/systemd/system/plymouth-kexec.service" 644 <<'HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_PLYMOUTH_KEXEC_SERVICE'
# Full unit override rather than a drop-in: systemd does not allow clearing
# After= in a drop-in (systemd.unit(5)). Removing getty@tty1.service and
# display-manager.service lets Plymouth start at the beginning of shutdown while
# the compositor is still alive, take DRM master via a KD_GRAPHICS VT switch
# (default/splash/shutdown-handoff), and scan out shutdown.png before
# hexciri-shutdown-splash.service releases sessions to exit.
[Unit]
Description=Show Plymouth Reboot with kexec Screen
After=plymouth-start.service
Before=systemd-kexec.service
DefaultDependencies=no
ConditionKernelCommandLine=!plymouth.enable=0
ConditionVirtualization=!container

[Service]
TimeoutStartSec=5s
ExecStartPre=-/usr/share/hexciri/default/splash/shutdown-handoff
ExecStart=/usr/bin/plymouthd --mode=shutdown --attach-to-session --tty=/dev/tty63
ExecStartPost=-/usr/bin/plymouth show-splash
ExecStartPost=-/usr/bin/plymouth --ping
Type=forking
RemainAfterExit=yes
HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_PLYMOUTH_KEXEC_SERVICE

install_new_file "etc/systemd/system/greetd.service.d/20-hexciri-shutdown-splash.conf" 644 <<'HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_GREETD_SERVICE_D_20_HEXCIRI_SHUTDOWN_SPLASH_CONF'
# Pull in hexciri-shutdown-splash.service when the display manager starts and
# order it after greetd so on shutdown it stops first, waiting for Plymouth to
# take the displays before greetd tears down.
[Unit]
Wants=hexciri-shutdown-splash.service
Before=hexciri-shutdown-splash.service
HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_GREETD_SERVICE_D_20_HEXCIRI_SHUTDOWN_SPLASH_CONF

install_new_file "etc/systemd/system/user@.service.d/30-hexciri-shutdown-splash.conf" 644 <<'HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_USER@_SERVICE_D_30_HEXCIRI_SHUTDOWN_SPLASH_CONF'
# Pull in hexciri-shutdown-splash.service and stop user managers (which own
# Wayland compositors like Hyprland) after it on shutdown so displays stay lit
# until Plymouth has taken over.
[Unit]
Wants=hexciri-shutdown-splash.service
Before=hexciri-shutdown-splash.service
HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_USER@_SERVICE_D_30_HEXCIRI_SHUTDOWN_SPLASH_CONF

install_new_file "etc/systemd/system/session-.scope.d/10-hexciri-shutdown-splash.conf" 644 <<'HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_SESSION__SCOPE_D_10_HEXCIRI_SHUTDOWN_SPLASH_CONF'
# On shutdown, stop login sessions after hexciri-shutdown-splash.service so the
# compositor keeps displays lit until Plymouth has taken over.
[Unit]
Before=hexciri-shutdown-splash.service
HEXCIRI_EOF_183_ETC_SYSTEMD_SYSTEM_SESSION__SCOPE_D_10_HEXCIRI_SHUTDOWN_SPLASH_CONF


# --- Staged-file edits (python, anchored, idempotent via markers) ---
# Patch 179 staged the splash writer + caller without the shutdown icon,
# and patch 181 staged the dracut start hook without the plymouth-start
# mask. Both files exist in FORK_OUT by now (apply.sh runs 179/180/181
# first); a missing one dies rather than silently skipping.
_PY_OUT="$_PATCHES_DIR/.plymouth-shutdown-edits-183.py"
cat > "$_PY_OUT" <<'PY'
import os
import sys

FORK_OUT = os.environ.get("FORK_OUT", "")
if not FORK_OUT:
    sys.exit("plymouth-shutdown-edits: FORK_OUT is required")

files = {
    "colors": os.path.join(FORK_OUT, "bin/hexciri-theme-set-splash-colors"),
    "caller": os.path.join(FORK_OUT, "bin/hexciri-theme-set-splash"),
    "hook": os.path.join(FORK_OUT, "usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh"),
}
texts = {}
for key, path in files.items():
    if not os.path.isfile(path):
        sys.exit(f"patch 183: staged file missing (patches 179/181 did not run?): {path}")
    texts[key] = open(path).read()
seen = []


def _die(msg):
    print("patch 183: " + msg, file=sys.stderr)
    sys.exit(1)


def edit(which, label, old, new, marker):
    text = texts[which]
    if marker in text:
        print(f"{label}: already present, skipping")
        seen.append(label)
        return "skipped"
    if text.count(old) != 1:
        _die(f"{label} anchor not found exactly once (count {text.count(old)})")
    texts[which] = text.replace(old, new, 1)
    print(f"patched: {label}")
    seen.append(label)
    return "patched"


# 1. The writer: the icon renderer lives beside it (same packaged-path
# logic as PACKAGED_PATH).
edit("colors", "writer-icon-path",
     """# The path etc/sudoers.d/hexciri-theme-splash names. The privileged half always
# runs from there, so the rule matches even where $HEXCIRI_PATH is a checkout.
PACKAGED_PATH=/usr/share/hexciri/bin/hexciri-theme-set-splash-colors
""",
     """# The path etc/sudoers.d/hexciri-theme-splash names. The privileged half always
# runs from there, so the rule matches even where $HEXCIRI_PATH is a checkout.
PACKAGED_PATH=/usr/share/hexciri/bin/hexciri-theme-set-splash-colors
# The shutdown-icon renderer lives beside the writer; the privileged half
# always runs from the packaged path, so this one is fixed too.
ICON_RENDERER=/usr/share/hexciri/bin/hexciri-theme-set-splash-icon
""",
     "ICON_RENDERER=")

# 2. The writer: the shutdown icon lives beside the login colors.
edit("colors", "writer-system-dir",
     """# The login screen's copy, which the greeter user reads. The path is fixed
# here: the caller chooses colors, never a path.
SYSTEM_DIR=/var/lib/hexciri/login
""",
     """# The login screen's copy, which the greeter user reads, and the shutdown
# icon beside it, which Plymouth reads. Both paths are fixed here: the
# caller chooses colors, never a path.
SYSTEM_DIR=/var/lib/hexciri/login
""",
     "icon beside it")

# 3. The writer: render the themed shutdown icon and publish it beside
# the login colors. A failed render deletes any stale icon, so the
# caller retries on the next theme change instead of trusting it.
edit("colors", "writer-publish-icon",
     """install -d -m 0755 -o root -g root "$SYSTEM_DIR"
publish "$SYSTEM_DIR/colors"
""",
     """# Renders the themed shutdown icon (the Hexciri wordmark shaded from the
# accent) and publishes it atomically beside the login colors, so Plymouth
# and the login screen show the same file. A failed render deletes any
# stale icon, so the caller retries on the next theme change.
publish_shutdown_icon() {
  local accent=$1 dest=$2
  staged=$(mktemp "${dest%/*}/.${dest##*/}.XXXXXXXX") || return 1
  "$ICON_RENDERER" "$accent" "$staged" || { discard_staged; return 1; }
  chmod 0644 "$staged" || { discard_staged; return 1; }
  mv -fT -- "$staged" "$dest" || { discard_staged; return 1; }
  staged=""
}

install -d -m 0755 -o root -g root "$SYSTEM_DIR"
if ! publish_shutdown_icon "$3" "$SYSTEM_DIR/shutdown.png"; then
  echo "hexciri-theme-set-splash-colors: cannot write $SYSTEM_DIR/shutdown.png" >&2
  rm -f "$SYSTEM_DIR/shutdown.png"
fi

publish "$SYSTEM_DIR/colors"
""",
     "publish_shutdown_icon")

# 4. The caller: the shutdown icon lives beside the colors.
edit("caller", "caller-icon-path",
     """SYSTEM_COPY=${HEXCIRI_SPLASH_COLORS_PATH:-/var/lib/hexciri/login/colors}
""",
     """SYSTEM_COPY=${HEXCIRI_SPLASH_COLORS_PATH:-/var/lib/hexciri/login/colors}
SHUTDOWN_ICON=${SYSTEM_COPY%/*}/shutdown.png
""",
     "SHUTDOWN_ICON=${SYSTEM_COPY")

# 5. The caller: skip the privileged write only when the colors AND the
# shutdown icon are already in place, or a missing icon never triggers
# a rewrite and the shutdown screen keeps the packaged fallback.
edit("caller", "caller-skip-icon",
     """# Skip the privileged write when the colors are already in place: this must
# match what the writer writes, or every theme change writes again.
expected="background=#$background"$'\\n'"foreground=#$foreground"$'\\n'"accent=#$accent"$'\\n'"error=#$error"
if [[ -f $SYSTEM_COPY && $(<"$SYSTEM_COPY") == "$expected" ]]; then
  exit 0
fi
""",
     """# Skip the privileged write when the colors and the shutdown icon are
# already in place: this must match what the writer writes, or every theme
# change writes again.
expected="background=#$background"$'\\n'"foreground=#$foreground"$'\\n'"accent=#$accent"$'\\n'"error=#$error"
if [[ -f $SYSTEM_COPY && -f $SHUTDOWN_ICON && $(<"$SYSTEM_COPY") == "$expected" ]]; then
  exit 0
fi
""",
     "-f $SHUTDOWN_ICON")

# 6. The dracut start hook: mask Plymouth's boot splash for this boot.
# The plymouth package wants plymouth-start.service from sysinit.target,
# and without the mask plymouthd --mode=boot would start in the real root
# and fight the dracut splash (181) for DRM. The mask is per-boot (/run
# moves into the real root), never persistent, so the shutdown units are
# unaffected. Upstream's run_hook does the same, before its splash check.
edit("hook", "start-hook-mask",
     """# getargbool's default is 0 here: no `splash` on the command line means
# no splash, the opposite of Plymouth's default-on.
getargbool 0 splash || return 0
""",
     """# The plymouth package stays installed for the shutdown splash, but its
# boot splash would start again in the real root after the switch
# (plymouth-start.service is wanted by sysinit.target). Mask that for
# this boot: /run moves into the real root.
mkdir -p /run/systemd/system
ln -sf /dev/null /run/systemd/system/plymouth-start.service

# getargbool's default is 0 here: no `splash` on the command line means
# no splash, the opposite of Plymouth's default-on.
getargbool 0 splash || return 0
""",
     "plymouth-start.service")

if not seen:
    _die("no staged-file edits applied or present")
for key, path in files.items():
    tmp = path + ".tmp183"
    open(tmp, "w").write(texts[key])
    os.replace(tmp, path)
print("patch 183: staged-file edits applied")
PY
INSTALLER_DIR="$INSTALLER_DIR" FORK_OUT="$FORK_OUT" python3 "$_PY_OUT"
rm -f "$_PY_OUT"
for _f in "$FORK_OUT/bin/hexciri-theme-set-splash-colors" "$FORK_OUT/bin/hexciri-theme-set-splash" "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh"; do
  bash -n "$_f" || die "bash -n failed on edited $_f"
done
info "  plymouth-shutdown: staged-file edits applied (shutdown icon publish + caller check + boot mask)"

printf '%s: staged-file edits applied\n' "${0##*/}" >>"$_patch_log"

# --- install.sh edits (python, anchored, idempotent via markers) ---
# Patch 178's pattern: one python block that edits install.sh in place,
# writing atomically so the running bash keeps reading the old inode.
# Each edit checks its marker first (already present: skip), then
# requires its anchor exactly once, or dies.
_PY_OUT="$_PATCHES_DIR/.plymouth-shutdown-install-edits-183.py"
cat > "$_PY_OUT" <<'PY'
import os
import sys

INSTALLER_DIR = os.environ.get("INSTALLER_DIR", "")
FORK_OUT = os.environ.get("FORK_OUT", "")
if not INSTALLER_DIR or not FORK_OUT:
    sys.exit("plymouth-shutdown-edits: INSTALLER_DIR and FORK_OUT are required")

path = os.path.join(INSTALLER_DIR, "install.sh")
s = open(path).read()
seen = []


def _die(msg):
    sys.exit("plymouth-shutdown-edits: " + msg)


def edit(label, old, new, marker):
    global s
    if marker in s:
        print(f"{label}: already present, skipping")
        seen.append(label)
        return "skipped"
    if s.count(old) != 1:
        _die(f"{label} anchor not found exactly once (count {s.count(old)})")
    s = s.replace(old, new, 1)
    print(f"patched: {label}")
    seen.append(label)
    return "patched"


# 1. Fresh installs: plymouth joins CORE_PKGS. The boot splash is the
# dracut one (181); this package is shutdown only.
edit("core-plymouth",
     """  polkit rtkit gnome-keyring libsecret
""",
     """  polkit rtkit gnome-keyring libsecret
  plymouth # Plymouth shutdown splash (patch 183): plymouthd + the hexciri theme for the shutdown screen; the boot splash is the dracut one (181), this package is shutdown only.
""",
     "plymouth # Plymouth shutdown splash")

# 2. Plymouth leaves the banned-subset list: the shutdown splash installs
# the package and stages default/plymouth/ plus its units.
edit("unban-plymouth",
     """  for banned in apps limine snapper plymouth docker; do
""",
     """  # Patch 183: plymouth left the banned list: the shutdown splash installs
  # the plymouth package and stages default/plymouth/ plus its units.
  for banned in apps limine snapper docker; do
""",
     "plymouth left the banned list")

# 3. Place the staged system files (plymouthd.conf, hold service, four
# plymouth-*.service overrides, three drop-ins, four dracut-module
# files), after patch 181's last boot-splash placement.
edit("place-staged-plymouth",
     """place_staged_system_file "usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" "$_SYSROOT/usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" 644
""",
     """place_staged_system_file "usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" "$_SYSROOT/usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" 644
# Patch 183: Plymouth shutdown splash. plymouthd.conf names the hexciri
# theme; the hold service keeps sessions alive until Plymouth takes over;
# the four plymouth-*.service files are full overrides (handoff first,
# then plymouthd on tty63); the drop-ins pull the hold service in from
# greetd, user managers and login sessions. The four dracut-module files
# are placed here too: patch 181 staged them but nothing ever copied
# FORK_OUT/usr/lib/dracut/ to the live system, so the module (and the
# boot mask its start hook gains) never landed.
place_staged_system_file "etc/plymouth/plymouthd.conf" "$_SYSROOT/etc/plymouth/plymouthd.conf" 644
place_staged_system_file "etc/systemd/system/hexciri-shutdown-splash.service" "$_SYSROOT/etc/systemd/system/hexciri-shutdown-splash.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/plymouth-reboot.service" "$_SYSROOT/etc/systemd/system/plymouth-reboot.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/plymouth-poweroff.service" "$_SYSROOT/etc/systemd/system/plymouth-poweroff.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/plymouth-halt.service" "$_SYSROOT/etc/systemd/system/plymouth-halt.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/plymouth-kexec.service" "$_SYSROOT/etc/systemd/system/plymouth-kexec.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/greetd.service.d/20-hexciri-shutdown-splash.conf" "$_SYSROOT/etc/systemd/system/greetd.service.d/20-hexciri-shutdown-splash.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/user@.service.d/30-hexciri-shutdown-splash.conf" "$_SYSROOT/etc/systemd/system/user@.service.d/30-hexciri-shutdown-splash.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/session-.scope.d/10-hexciri-shutdown-splash.conf" "$_SYSROOT/etc/systemd/system/session-.scope.d/10-hexciri-shutdown-splash.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" 755
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" 755
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-late.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-late.sh" 755
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-emergency.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-emergency.sh" 755
""",
     "hexciri-shutdown-splash.service")

# 4. The provision step, inside the fork+placement guard (so it runs on a
# patch-only `hexciri update`, where --re-apply skips system provisioning
# and the post-placement provision region): install plymouth if missing,
# copy the theme to /usr/share/plymouth/themes/hexciri/, render the
# shutdown icon once, and run the hash-gated initramfs sync so the
# dracut module + boot mask land in the image. Best-effort throughout:
# a failure warns, it never fails the update.
edit("shutdown-splash-step",
     """unset _MTL_SYSROOT _MTL_CPUINFO _MTL_POWER_SUPPLY _MTL_CONFIG _MTL_DROPIN_DIR _MTL_DROPIN _MTL_DROPIN_CONTENT _MTL_CPU_MODEL _MTL_IS_INTEL _MTL_HAS_BATTERY

fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)
""",
     """unset _MTL_SYSROOT _MTL_CPUINFO _MTL_POWER_SUPPLY _MTL_CONFIG _MTL_DROPIN_DIR _MTL_DROPIN _MTL_DROPIN_CONTENT _MTL_CPU_MODEL _MTL_IS_INTEL _MTL_HAS_BATTERY

# --- Plymouth shutdown splash (Omarchy 4.6, patch 183) ---
# Inside the fork+placement guard on purpose: a patch-only `hexciri
# update` runs --re-apply, which skips system provisioning (CORE_PKGS)
# and the post-placement provision region, so the package, the theme
# copy, the icon render and the initramfs sync would never run on the
# update that delivers this patch. Everything here is best-effort and
# idempotent: --needed skips an installed plymouth, the theme copy
# replaces the same files, the icon render no-ops when colors + icon
# are current, and the sync rebuilds only when its input hash changed.
# A failure warns, it never fails the update.
step "Setting up the Plymouth shutdown splash (plymouth + theme + icon)"
if [ -x /usr/bin/plymouthd ]; then
  info "  shutdown splash: plymouth already installed"
elif sudo pacman -S --needed --noconfirm plymouth >/dev/null 2>&1; then
  info "  shutdown splash: plymouth installed"
else
  warn "  shutdown splash: could not install plymouth (install by hand: sudo pacman -S plymouth); the shutdown screen stays black until it is installed"
fi
if [ -d "$HEXCIRI_PATH/default/plymouth" ] && [ -x /usr/bin/plymouthd ]; then
  if sudo rm -rf /usr/share/plymouth/themes/hexciri && sudo cp -a "$HEXCIRI_PATH/default/plymouth" /usr/share/plymouth/themes/hexciri; then
    info "  shutdown splash: theme installed to /usr/share/plymouth/themes/hexciri"
  else
    warn "  shutdown splash: could not install the plymouth theme (copy by hand: sudo cp -a $HEXCIRI_PATH/default/plymouth /usr/share/plymouth/themes/hexciri)"
  fi
else
  warn "  shutdown splash: theme source $HEXCIRI_PATH/default/plymouth missing or plymouth not installed, theme not installed"
fi
if [ -x "$HEXCIRI_PATH/bin/hexciri-theme-set-splash" ]; then
  "$HEXCIRI_PATH/bin/hexciri-theme-set-splash" 2>/dev/null && info "  shutdown splash: shutdown icon rendered to /var/lib/hexciri/login/shutdown.png" || info "  shutdown splash: could not render the shutdown icon (next theme change retries)"
fi
if [ -x "$HEXCIRI_PATH/bin/hexciri-boot-sync-dracut" ] && command -v dracut-rebuild >/dev/null 2>&1; then
  sudo "$HEXCIRI_PATH/bin/hexciri-boot-sync-dracut" 2>/dev/null && info "  shutdown splash: initramfs in sync (dracut module + boot mask)" || warn "  shutdown splash: initramfs sync failed (run hexciri-boot-sync-dracut by hand)"
fi

fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)
""",
     "Setting up the Plymouth shutdown splash")

if not seen:
    _die("no install.sh edits applied or present")
tmp = path + ".tmp183"
open(tmp, "w").write(s)
os.replace(tmp, path)
print("patch 183: install.sh edits applied")
PY
INSTALLER_DIR="$INSTALLER_DIR" FORK_OUT="$FORK_OUT" python3 "$_PY_OUT"
rm -f "$_PY_OUT"
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on edited install.sh"
info "  plymouth-shutdown: install.sh edits applied (CORE_PKGS, banned list, placement, provision step)"

printf '%s: install.sh edits applied\n' "${0##*/}" >>"$_patch_log"

# Syntax + shape checks: bash -n on every new/edited bash file, a
# compile + trial render of the icon renderer, PNG dimensions on the
# staged images, and the key paths on the staged files.
for _f in "$FORK_OUT/default/splash/shutdown-handoff" \
  "$FORK_OUT/bin/hexciri-theme-set-splash-colors" \
  "$FORK_OUT/bin/hexciri-theme-set-splash" \
  "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh"; do
  bash -n "$_f" || die "bash -n failed on patched $_f"
done
python3 -c "compile(open('$FORK_OUT/bin/hexciri-theme-set-splash-icon').read(), 'hexciri-theme-set-splash-icon', 'exec')" || die "py_compile failed on hexciri-theme-set-splash-icon"
_TMP_ICON="$(mktemp)"
"$FORK_OUT/bin/hexciri-theme-set-splash-icon" a8cd76 "$_TMP_ICON" || die "shutdown icon render failed"
python3 - "$_TMP_ICON" <<'PY' || die "shutdown icon is not a 456x72 PNG"
import struct
import sys
data = open(sys.argv[1], 'rb').read()
assert data[:8] == b'\x89PNG\r\n\x1a\n', "not a PNG"
w, h = struct.unpack(">II", data[16:24])
assert (w, h) == (456, 72), "icon is %sx%s, expected 456x72" % (w, h)
PY
rm -f "$_TMP_ICON"
python3 - "$FORK_OUT/default/plymouth" <<'PY' || die "staged plymouth PNGs have wrong dimensions"
import os
import struct
import sys
expected = {
    "logo.png": (912, 144),
    "shutdown.png": (3840, 2160),
    "lock.png": (84, 96),
    "entry.png": (286, 48),
    "bullet.png": (14, 14),
    "progress_box.png": (300, 10),
    "progress_bar.png": (300, 10),
}
for name, (ew, eh) in expected.items():
    data = open(os.path.join(sys.argv[1], name), 'rb').read()
    assert data[:8] == b'\x89PNG\r\n\x1a\n', f"{name} is not a PNG"
    w, h = struct.unpack(">II", data[16:24])
    assert (w, h) == (ew, eh), f"{name} is {w}x{h}, expected {ew}x{eh}"
PY
grep -Fq '/usr/share/hexciri/default/splash/shutdown-handoff' "$FORK_OUT/etc/systemd/system/hexciri-shutdown-splash.service" || die "hold service does not point at /usr/share/hexciri/default/splash/shutdown-handoff"
grep -Fq '/usr/share/hexciri/default/splash/shutdown-handoff' "$FORK_OUT/etc/systemd/system/plymouth-reboot.service" || die "plymouth-reboot override does not point at the handoff"
grep -Fq 'Theme=hexciri' "$FORK_OUT/etc/plymouth/plymouthd.conf" || die "plymouthd.conf does not name Theme=hexciri"
grep -Fq '/var/lib/hexciri/login/shutdown.png' "$FORK_OUT/default/plymouth/hexciri.script" || die "hexciri.script does not read /var/lib/hexciri/login/shutdown.png"
grep -Fq 'publish_shutdown_icon' "$FORK_OUT/bin/hexciri-theme-set-splash-colors" || die "splash-colors writer has no publish_shutdown_icon"
grep -Fq 'SHUTDOWN_ICON' "$FORK_OUT/bin/hexciri-theme-set-splash" || die "splash caller has no SHUTDOWN_ICON check"
grep -Fq 'plymouth-start.service' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" || die "dracut start hook has no plymouth-start mask"
grep -Fq 'ImageDir=/usr/share/plymouth/themes/hexciri' "$FORK_OUT/default/plymouth/hexciri.plymouth" || die "hexciri.plymouth does not name the hexciri theme dir"
if grep -rn '/usr/share/omarchy\|/var/lib/omarchy\|/run/omarchy\|omarchy-[a-z]' "$FORK_OUT/default/plymouth" "$FORK_OUT/default/splash/shutdown-handoff" "$FORK_OUT/bin/hexciri-theme-set-splash-icon" "$FORK_OUT/etc/plymouth" "$FORK_OUT/etc/systemd/system/hexciri-shutdown-splash.service" "$FORK_OUT/etc/systemd/system/plymouth-reboot.service" "$FORK_OUT/etc/systemd/system/plymouth-poweroff.service" "$FORK_OUT/etc/systemd/system/plymouth-halt.service" "$FORK_OUT/etc/systemd/system/plymouth-kexec.service" "$FORK_OUT/etc/systemd/system/greetd.service.d" "$FORK_OUT/etc/systemd/system/user@.service.d" "$FORK_OUT/etc/systemd/system/session-.scope.d" "$FORK_OUT/bin/hexciri-theme-set-splash" "$FORK_OUT/bin/hexciri-theme-set-splash-colors" "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" 2>/dev/null | grep -v 'Omarchy 4.6\|upstream Omarchy\|from upstream\|omarchy-theme-color' | grep -q .; then
  die "an omarchy-named path or bin survived the rename in the staged shutdown-splash files"
fi
printf 'plymouth-shutdown patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  plymouth-shutdown: Omarchy 4.6 Plymouth shutdown splash staged (theme + units + handoff + shutdown icon; installer edits next)"


printf 'plymouth-shutdown patch: done (%d new files staged, install.sh edited)\n' "$CHANGED" >>"$_patch_log"
