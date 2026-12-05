#!/usr/bin/env bash
# Hexciri fork patch 149: Xbox controller stack (upstream #21258, #8489,
# #12895, #20586 + the generic parts of #21448, #21477, #21486).
#
# What upstream does, commit by commit:
# - #21258 (6d85619): BlueZ device privacy (new bin
#   omarchy-apply-bluetooth-privacy) so BLE Xbox controllers keep their
#   pairing; the Xbox installer calls it, the menu offers Xbox Controllers
#   until `--check` passes, and first installs get it when nothing is paired.
# - #8489 (cdded80): keep wired Xbox controllers working: the installer
#   stops blacklisting xpad (xpadneo is Bluetooth-only, xpad drives USB),
#   and the remover only clears a blacklist the Xbox installer wrote.
# - #12895 (4c13dc3): the installer stops adding the user to the input
#   group (uaccess gives the active seat's user the joystick nodes).
# - #20586 (be242b2): controller udev rules (steam-devices) join the
#   Battle.net, Heroic, Lutris, and RetroArch installers (x86_64 only
#   for RetroArch) plus the Gaming Tools installer.
# - #21448 (b164127) / #21486 (dfe16c2) / #21477 (6c4485a): install the
#   PREBUILT SIGNED xpadneo module (linux-omarchy-xpadneo) on
#   linux-omarchy, with an IgnorePkg pin check; the menu/remover/
#   provision-owner conditions learn the plain xpadneo package.
#
# Fork evaluation (stock Arch kernel, no linux-omarchy):
# - PORTED whole: #21258 (privacy bin + installer call + menu gate),
#   #8489 (xpad kept, installer-only blacklist cleanup in remover),
#   #12895 (no input group), #20586 (steam-devices in the four gaming
#   installers; the Gaming Tools installer has NO fork target, the fork
#   has no install-gaming-tools bin, so that hunk is skipped).
# - PORTED in part: from #21448/#21486, the modprobe-with-reboot-hint
#   shape and the Secure Boot DKMS message (adapted: it names enrolling
#   a key or disabling Secure Boot, not linux-omarchy); from #21477,
#   the menu/remover xpadneo || xpadneo-dkms conditions.
# - SKIPPED: the prebuilt/signed module install itself and the
#   IgnorePkg pin check (linux-omarchy only; Hexciri runs the Arch
#   kernel, DKMS is the driver); install/hardware/xbox-controllers.sh
#   and install/hardware/bluetooth-privacy.sh (install/hardware/ is
#   not copied into FORK_OUT; the Xbox installer call covers the
#   privacy setup, and the menu gate offers it until --check passes);
#   install/omarchy-other.packages (no fork equivalent);
#   bin/omarchy-provision-owner (net zero: #21448 adds the xpadneo
#   check, #21477 removes it again, pin and HEAD are identical);
#   migrations/ (the fork has no migrations/ dir or runner) and the
#   test files (no test/ dir in FORK_OUT).
# - The remover's pkg-drop list keeps `xpadneo xpadneo-dkms` but drops
#   upstream's linux-omarchy-*-xpadneo variants: those packages can
#   never exist on an Arch-kernel Hexciri machine.
#
# Standalone: bash v2/patches/149-xbox-controllers.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "149-xbox-controllers.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "149-xbox-controllers.sh: $1" >&2; exit 1; }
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

# --- 1. Bluetooth privacy bin (upstream #21258, renamed) ---
step "Staging hexciri-apply-bluetooth-privacy (upstream #21258)"
install_new_file "bin/hexciri-apply-bluetooth-privacy" 755 <<'HEXCIRI_EOF_BT_PRIVACY'
#!/bin/bash

# hexciri:summary=Turn on BlueZ device privacy so Bluetooth LE controllers keep their pairing
# hexciri:requires-sudo=true
# hexciri:hidden=true

set -e

# Without host privacy, the kernel leaves the identity key (IRK and identity
# address) out of the keys it distributes when pairing over Bluetooth LE. Xbox
# Wireless Controllers on BLE firmware 5.x complete such a pairing but discard
# it: the light keeps flashing, and every reconnect fails with "PIN or Key
# Missing" until the controller is paired again. Windows, Android and SteamOS
# distribute the identity key, which is why the same controller works there.
# `Privacy = device` makes the kernel distribute it.
#
# Any explicit setting, off included, is someone's choice and is left alone:
# migrations run once per user, so replacing an `off` would undo it for the
# whole machine every time another account updates.

conf=/etc/bluetooth/main.conf

# --no-restart leaves the change for bluetoothd's next start instead of dropping live connections now.
restart=true
[[ ${1:-} == --no-restart ]] && restart=false

as_root() {
  if (( EUID == 0 )); then
    "$@"
  else
    sudo "$@"
  fi
}

# A restart that never happened (refused, or interrupted after the write) leaves
# the daemon on the old file; a later run finishes it.
daemon_predates_conf() {
  local started modified
  systemctl is-active --quiet bluetooth.service || return 1
  started=$(systemctl show bluetooth.service -p ActiveEnterTimestamp --value --timestamp=us+utc)
  [[ -n $started ]] || return 1
  started=$(LC_ALL=C date -d "$started" +%s%6N) || return 1
  modified=$(LC_ALL=C stat -L -c %.6Y "$conf")
  (( 10#$started < 10#${modified/./} ))
}

if [[ ! -f $conf ]]; then
  [[ ${1:-} == --check ]] && exit 1
  echo "No $conf to configure; skipping Bluetooth privacy."
  exit 0
fi

# A header is [General] only as written; BlueZ reads "[ General ]" as another group.
current=$(awk '
  /^[[:space:]]*\[/ { section = $0; gsub(/^[[:space:]]+|[[:space:]]+$/, "", section) }
  section == "[General]" && /^[[:space:]]*Privacy[[:space:]]*=/ {
    value = $0
    sub(/^[^=]*=[[:space:]]*/, "", value)
    sub(/[[:space:]]+$/, "", value)
  }
  END { print value }
' "$conf")

# --check answers whether privacy is decided and in effect, so the Xbox menu entry can offer it until then.
if [[ ${1:-} == --check ]]; then
  [[ -n $current ]] || exit 1
  [[ $current == "device" ]] && daemon_predates_conf && exit 1
  exit 0
fi

if [[ $current == "off" ]]; then
  echo "Bluetooth privacy is turned off in $conf; leaving it. Bluetooth LE Xbox controllers won't keep their pairing until it is set to device."
elif [[ -n $current ]]; then
  echo "Bluetooth privacy is already set ($current); leaving it."
  if $restart && [[ $current == "device" ]] && daemon_predates_conf; then
    as_root systemctl try-restart bluetooth.service
  fi
else
  echo "Enabling Bluetooth device privacy. Bluetooth LE devices paired before this may need pairing again."

  updated=$(awk '
    /^[[:space:]]*\[/ { section = $0; gsub(/^[[:space:]]+|[[:space:]]+$/, "", section) }
    section == "[General]" && /^[[:space:]]*Privacy[[:space:]]*=/ { next }
    { print }
    section == "[General]" && !added && /^[[:space:]]*\[/ {
      print "Privacy = device"
      added = 1
    }
    END { if (!added) printf "\n[General]\nPrivacy = device\n" }
  ' "$conf")

  # Write beside the real file and rename, so an interrupted write never
  # truncates main.conf and a symlinked one stays a symlink.
  target=$(readlink -f "$conf")
  staged=$(as_root mktemp "$target.XXXXXX")
  trap 'as_root rm -f -- "$staged"' EXIT
  as_root tee "$staged" >/dev/null <<<"$updated"
  as_root chmod --reference="$target" "$staged"
  as_root chown --reference="$target" "$staged"
  as_root mv -f "$staged" "$target"
  trap - EXIT

  # Only a running daemon needs the restart; an inactive one reads the file
  # when it starts.
  if $restart; then
    as_root systemctl try-restart bluetooth.service
  else
    echo "It takes effect the next time Bluetooth starts, after a reboot at the latest."
  fi
fi
HEXCIRI_EOF_BT_PRIVACY

# --- 2. Xbox installer/remover/menu + steam-devices in gaming installers ---
step "Porting the Xbox controller stack (upstream #21258/#8489/#12895/#20586)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 149 python edit failed"; }
import json
import re
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
# Anchor note: the xpadneo-dkms and heroic-games-launcher-bin lines
# below are the POST-patch-13 text. Patch 13 rewrites both
# `hexciri-pkg-add <pkg>` calls to `hexciri-pkg-aur-add <pkg>` (both
# packages are AUR-only; plain pkg-add fails with "target not found"),
# and it runs before 149 in MANIFEST order, so 149's anchors must match
# the aur-add form and its NEW text must keep it, never revert it.
OLD_INSTALLER_TOP = """# Install xpadneo to ensure controllers work out of the box
hexciri-pkg-aur-add xpadneo-dkms

# Prevent xpad/xpadneo driver conflict
echo blacklist xpad | sudo tee /etc/modprobe.d/blacklist-xpad.conf >/dev/null
echo hid_xpadneo | sudo tee /etc/modules-load.d/xpadneo.conf >/dev/null
"""

NEW_INSTALLER_TOP = """# Hexciri runs the stock Arch kernel, so the prebuilt signed xpadneo
# module upstream ships for its own kernel does not exist here; DKMS is
# the driver. The prebuilt/signed installer logic from upstream #21448
# and #21486 is skipped for that reason; the rest below is the generic
# part of the stack (wired xpad kept, no input group, BLE privacy).
hexciri-pkg-aur-add xpadneo-dkms

# Load xpadneo for Bluetooth controllers while keeping xpad available for USB controllers
echo hid_xpadneo | sudo tee /etc/modules-load.d/xpadneo.conf >/dev/null

# BLE controllers discard a pairing that doesn't include the host's identity key
hexciri-apply-bluetooth-privacy
"""

OLD_INSTALLER_TAIL = """# Ensure user is in the input group (controllers need it)
needs_reboot=false
if ! id -nG "$USER" | grep -qw input; then
  sudo usermod -aG input "$USER"
  needs_reboot=true
fi

# Swap drivers in the running kernel so a reboot isn't needed otherwise
if lsmod | grep -q '^xpad '; then
  sudo modprobe -r xpad 2>/dev/null || needs_reboot=true
fi

if $needs_reboot; then
  gum confirm --affirmative "$(hexciri-i18n common.yes)" --negative "$(hexciri-i18n common.no)" "$(hexciri-i18n xbox.rebootNeeded)" && sudo reboot now
  exit 0
fi

sudo modprobe hid_xpadneo
"""

NEW_INSTALLER_TAIL = """# Controllers need no input group: uaccess gives the active seat's user the joystick
# nodes, while input would let any process they run read and inject keystrokes.

# After a kernel update without a reboot, the module exists only for the kernel that has not booted yet.
if ! sudo modprobe hid_xpadneo; then
  if hexciri-pkg-present xpadneo-dkms && grep -qs -e '\\[integrity\\]' -e '\\[confidentiality\\]' /sys/kernel/security/lockdown; then
    echo "Secure Boot refuses the driver DKMS built. Enroll a key for the DKMS module, or disable Secure Boot, to load it."
  else
    echo "Reboot to load the Xbox controller driver."
  fi
fi
"""

OLD_REMOVER_SUMMARY = """# omarchy:summary=Remove the xpadneo Xbox controller driver and undo its module/blacklist config.
"""

NEW_REMOVER_SUMMARY = """# omarchy:summary=Remove the xpadneo Xbox controller driver and its module config.
"""

OLD_REMOVER_BODY = """hexciri-pkg-drop xpadneo-dkms

sudo rm -f /etc/modprobe.d/blacklist-xpad.conf /etc/modules-load.d/xpadneo.conf

echo ""
echo "Xbox controller support removed. Reboot to fully unload xpadneo and restore xpad."
"""

NEW_REMOVER_BODY = """echo "Removing Xbox controller Bluetooth support..."
# Only the Xbox installer's own blacklist: hid-tmff2 suggests the same file for Thrustmaster wheels.
installer_ran=false
[[ -e /etc/modules-load.d/xpadneo.conf ]] || hexciri-pkg-present xpadneo-dkms && installer_ran=true

hexciri-pkg-drop xpadneo xpadneo-dkms

legacy_blacklist=/etc/modprobe.d/blacklist-xpad.conf
if $installer_ran && [[ -f $legacy_blacklist ]]; then
  contents=$(sudo cat -- "$legacy_blacklist")
  if [[ $contents == "blacklist xpad" ]]; then
    sudo rm -f -- "$legacy_blacklist"
  fi
fi

sudo rm -f -- /etc/modules-load.d/xpadneo.conf

echo ""
echo "Xbox controller Bluetooth support removed. Reboot to fully unload xpadneo."
"""

OLD_MENU_INSTALL = """  "install.gaming.xbox-controllers": {"icon":"󰂯","label":"Xbox Controllers","disabled":"hexciri-pkg-present xpadneo-dkms","action":"hexciri-launch-floating-terminal-with-presentation hexciri-install-gaming-xbox-controllers"},
"""

NEW_MENU_INSTALL = """  "install.gaming.xbox-controllers": {"icon":"󰂯","label":"Xbox Controllers","disabled":"{ hexciri-pkg-present xpadneo || hexciri-pkg-present xpadneo-dkms; } && hexciri-apply-bluetooth-privacy --check","action":"hexciri-launch-floating-terminal-with-presentation hexciri-install-gaming-xbox-controllers"},
"""

OLD_MENU_REMOVE = """  "remove.gaming.xbox-controllers": {"icon":"󰖺","label":"Xbox Controllers (󰂯)","when":"hexciri-pkg-present xpadneo-dkms","action":"hexciri-launch-floating-terminal-with-presentation hexciri-remove-gaming-xbox-controllers"},
"""

NEW_MENU_REMOVE = """  "remove.gaming.xbox-controllers": {"icon":"󰖺","label":"Xbox Controllers (󰂯)","when":"hexciri-pkg-present xpadneo || hexciri-pkg-present xpadneo-dkms","action":"hexciri-launch-floating-terminal-with-presentation hexciri-remove-gaming-xbox-controllers"},
"""

# steam-devices (#20586) in the four gaming installers that exist in the
# fork. The Gaming Tools installer has no fork target (no
# install-gaming-tools bin in FORK_OUT), so that hunk is skipped.
OLD_BNET_PKG = """hexciri-pkg-add umu-launcher
"""
NEW_BNET_PKG = """hexciri-pkg-add umu-launcher steam-devices
"""
OLD_HEROIC_PKG = """hexciri-pkg-aur-add heroic-games-launcher-bin
"""
NEW_HEROIC_PKG = """hexciri-pkg-aur-add heroic-games-launcher-bin steam-devices
"""
OLD_LUTRIS_PKG = """hexciri-pkg-add lutris umu-launcher wine-staging wine-mono wine-gecko winetricks python-protobuf
"""
NEW_LUTRIS_PKG = """hexciri-pkg-add lutris umu-launcher wine-staging wine-mono wine-gecko winetricks python-protobuf steam-devices
"""
OLD_RETRO_TAIL = """  libretro-database-git \\
  retroarch-joypad-autoconfig-git

# Set up ~/Games for BIOS files and ROMs
"""
NEW_RETRO_TAIL = """  libretro-database-git \\
  retroarch-joypad-autoconfig-git

# Controller udev rules (DualSense, DualShock, Switch Pro, 8BitDo, etc.) live in multilib (x86_64 only).
if hexciri-hw-x86; then
  hexciri-pkg-add steam-devices
fi

# Set up ~/Games for BIOS files and ROMs
"""

REPLACEMENTS = [
    ("bin/hexciri-install-gaming-xbox-controllers",
     OLD_INSTALLER_TOP, NEW_INSTALLER_TOP,
     "xbox installer: DKMS driver, xpad kept for USB, BLE privacy call"),
    ("bin/hexciri-install-gaming-xbox-controllers",
     OLD_INSTALLER_TAIL, NEW_INSTALLER_TAIL,
     "xbox installer: no input group, modprobe with Secure Boot hint"),
    ("bin/hexciri-remove-gaming-xbox-controllers",
     OLD_REMOVER_SUMMARY, NEW_REMOVER_SUMMARY,
     "xbox remover: summary"),
    ("bin/hexciri-remove-gaming-xbox-controllers",
     OLD_REMOVER_BODY, NEW_REMOVER_BODY,
     "xbox remover: installer-only blacklist cleanup"),
    ("default/hexciri/hexciri-menu.jsonc",
     OLD_MENU_INSTALL, NEW_MENU_INSTALL,
     "menu: Xbox install offered until xpadneo + bluetooth privacy --check"),
    ("default/hexciri/hexciri-menu.jsonc",
     OLD_MENU_REMOVE, NEW_MENU_REMOVE,
     "menu: Xbox remove offered for xpadneo or xpadneo-dkms"),
    ("bin/hexciri-install-gaming-battlenet",
     OLD_BNET_PKG, NEW_BNET_PKG,
     "battlenet: steam-devices for controller udev rules"),
    ("bin/hexciri-install-gaming-heroic",
     OLD_HEROIC_PKG, NEW_HEROIC_PKG,
     "heroic: steam-devices for controller udev rules"),
    ("bin/hexciri-install-gaming-lutris",
     OLD_LUTRIS_PKG, NEW_LUTRIS_PKG,
     "lutris: steam-devices for controller udev rules"),
    ("bin/hexciri-install-gaming-retroarch",
     OLD_RETRO_TAIL, NEW_RETRO_TAIL,
     "retroarch: steam-devices for controller udev rules (x86_64 only)"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

# The menu jsonc must still parse exactly like the shell parses it
# (patch 02's rule: one bad row empties the whole menu).
menu_path = root + "/default/hexciri/hexciri-menu.jsonc"
menu_raw = open(menu_path).read()
menu_stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', menu_raw, flags=re.M)
menu_stripped = re.sub(r',(\s*[}\]])', r'\1', menu_stripped)
try:
    menu_parsed = json.loads(menu_stripped)
except Exception as e:
    print("ERROR: menu jsonc does not parse after the Xbox edit: %s" % e, file=sys.stderr)
    sys.exit(1)
for _r in ('apps', 'appearance', 'trigger', 'setup', 'install', 'remove', 'update', 'learn', 'system'):
    if _r not in menu_parsed:
        print("ERROR: menu jsonc missing root entry %s after the Xbox edit" % _r, file=sys.stderr)
        sys.exit(1)

for label in changed:
    print("patched: %s" % label)
print("xbox controllers patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
for _bin in hexciri-install-gaming-xbox-controllers hexciri-remove-gaming-xbox-controllers hexciri-apply-bluetooth-privacy hexciri-install-gaming-battlenet hexciri-install-gaming-heroic hexciri-install-gaming-lutris hexciri-install-gaming-retroarch; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
if grep -q 'blacklist xpad' "$FORK_OUT/bin/hexciri-install-gaming-xbox-controllers"; then
  die "xbox installer still blacklists xpad, wired controllers stay broken"
fi
if grep -q 'usermod -aG input' "$FORK_OUT/bin/hexciri-install-gaming-xbox-controllers"; then
  die "xbox installer still adds the user to the input group"
fi
grep -q 'hexciri-apply-bluetooth-privacy' "$FORK_OUT/bin/hexciri-install-gaming-xbox-controllers" || die "xbox installer lost the bluetooth-privacy call"
grep -q 'hexciri-apply-bluetooth-privacy --check' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || die "menu lost the bluetooth-privacy --check gate"
for _bin in hexciri-install-gaming-battlenet hexciri-install-gaming-heroic hexciri-install-gaming-lutris hexciri-install-gaming-retroarch; do
  grep -q 'steam-devices' "$FORK_OUT/bin/$_bin" || die "$_bin lost steam-devices"
done
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-apply-bluetooth-privacy"; then
  die "upstream 'omarchy' reference survived in hexciri-apply-bluetooth-privacy"
fi
printf 'xbox controllers patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 149: Xbox stack (BLE privacy, wired xpad kept, no input group, steam-devices; prebuilt/signed module skipped, Arch kernel)"
