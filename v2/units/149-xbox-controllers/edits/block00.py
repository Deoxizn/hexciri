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
