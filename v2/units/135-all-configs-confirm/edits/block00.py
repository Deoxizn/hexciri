import sys

root = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


# 1. reinstall-configs: confirm after the root check, before the reset.
rel1 = "bin/hexciri-reinstall-configs"
try:
    with open(root + "/" + rel1, encoding="utf-8") as f:
        s1 = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot add the confirm guard" % rel1)

MARKER1 = "# Patch 135: confirm before resetting all configs"
if MARKER1 in s1:
    print("reinstall-configs confirm guard: already present, skipping")
else:
    OLD1 = '''echo "Resetting Hexciri user configs to shipped defaults..."'''
    NEW1 = '''# Patch 135: confirm before resetting all configs. This command
# replays /etc/skel over $HOME, overwriting every user config change.
# The "All configs" menu row runs it directly with no prompt, so
# confirm here. A "no" (or a missing gum, which fails the confirm)
# exits 0 without touching anything. Skipped when
# HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1, which hexciri-reinstall sets
# because it already confirmed above.
if [ -z "${HEXCIRI_REINSTALL_CONFIGS_CONFIRMED:-}" ]; then
  if ! gum confirm "Reset ALL Hexciri configs to shipped defaults? Your config changes will be overwritten."; then
    exit 0
  fi
fi

echo "Resetting Hexciri user configs to shipped defaults..."'''
    if s1.count(OLD1) != 1:
        _die("anchor not found exactly once in %s (count %d): Resetting echo" % (rel1, s1.count(OLD1)))
    s1 = s1.replace(OLD1, NEW1, 1)
    with open(root + "/" + rel1, "w", encoding="utf-8") as f:
        f.write(s1)
    print("patched: reinstall-configs confirms before resetting all configs")

# 2. reinstall: set the skip var (it already confirmed above).
rel2 = "bin/hexciri-reinstall"
try:
    with open(root + "/" + rel2, encoding="utf-8") as f:
        s2 = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot set the confirm skip" % rel2)

MARKER2 = "HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1 hexciri-reinstall-configs"
if MARKER2 in s2:
    print("reinstall confirm skip: already present, skipping")
else:
    OLD2 = "  hexciri-reinstall-configs\n"
    NEW2 = "  HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1 hexciri-reinstall-configs\n"
    if s2.count(OLD2) != 1:
        _die("anchor not found exactly once in %s (count %d): reinstall-configs call" % (rel2, s2.count(OLD2)))
    s2 = s2.replace(OLD2, NEW2, 1)
    with open(root + "/" + rel2, "w", encoding="utf-8") as f:
        f.write(s2)
    print("patched: reinstall skips the inner confirm (already confirmed above)")

# 3. reinstall-configs: refresh-limine / refresh-plymouth do not exist in
# the fork (Limine is not Hexciri's bootloader; Plymouth only draws the
# shutdown splash). Under set -e the unguarded calls aborted the whole
# reset before camera/video-decode ran. Guard them like nvim below.
rel3 = "bin/hexciri-reinstall-configs"
with open(root + "/" + rel3, encoding="utf-8") as f:
    s3 = f.read()
MARKER3 = "if hexciri-cmd-present hexciri-refresh-limine; then"
if MARKER3 in s3:
    print("reinstall-configs refresh guards: already present, skipping")
else:
    OLD3 = "hexciri-refresh-limine\nhexciri-refresh-plymouth\n"
    NEW3 = ("if hexciri-cmd-present hexciri-refresh-limine; then hexciri-refresh-limine; fi\n"
            "if hexciri-cmd-present hexciri-refresh-plymouth; then hexciri-refresh-plymouth; fi\n")
    if s3.count(OLD3) != 1:
        _die("anchor not found exactly once in %s (count %d): refresh calls" % (rel3, s3.count(OLD3)))
    s3 = s3.replace(OLD3, NEW3, 1)
    with open(root + "/" + rel3, "w", encoding="utf-8") as f:
        f.write(s3)
    print("patched: reinstall-configs guards missing limine/plymouth refresh helpers")

# 4. reinstall-pkgs: Hexciri has no update channels, no Hexciri package
# repository and no Omarchy package-list composition. The old script
# called hexciri-refresh-pacman and hexciri-pkg-defaults, neither of which
# exists here. Reinstall what is actually installed from the configured
# repos instead.
rel4 = "bin/hexciri-reinstall-pkgs"
try:
    with open(root + "/" + rel4, encoding="utf-8") as f:
        s4 = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot drop the missing channel helpers" % rel4)

OLD4_SUMMARY = "# omarchy:summary=Reinstall all default Hexciri packages from the stable channel, or on Apple Silicon the edge channel"
NEW4_SUMMARY = "# omarchy:summary=Reinstall every explicitly installed package from the configured repositories"
if OLD4_SUMMARY in s4:
    s4 = s4.replace(OLD4_SUMMARY, NEW4_SUMMARY, 1)
    with open(root + "/" + rel4, "w", encoding="utf-8") as f:
        f.write(s4)
    print("patched: reinstall-pkgs summary (no channels)")

OLD4 = '''# Reinstall all default Hexciri packages from the platform's default channel
# (stable, or edge on Apple Silicon) and downgrade any packages that are too new.

# Set the package repository to the platform's default channel
source "$HEXCIRI_PATH/install/helpers/pacman.sh"
platform=$(hexciri-hw-platform)
channel=$(omarchy_pacman_default_channel "$platform")
hexciri-refresh-pacman "$channel"

# Downgrade any packages to that channel's setup
hexciri-update-pacman -Suu --noconfirm

# Ensure this platform's default packages are installed
default_packages=$(hexciri-pkg-defaults)
# pipewire-jack conflicts with jack and jack2, and --ask 4 below would remove
# them for it, so a machine that kept either keeps it.
if hexciri-pkg-present jack2 || hexciri-pkg-present jack; then
  default_packages=$(grep -vx pipewire-jack <<<"$default_packages")
fi
mapfile -t packages <<<"$default_packages"
# --ask 4 accepts removing a stock package a default replaces, such as
# power-profiles-daemon for hexciri-power-profiles-daemon.
hexciri-update-pacman -Syu --noconfirm --ask 4 --needed "${packages[@]}"
'''
NEW4 = '''# Hexciri has no update channels, no Hexciri package repository and no
# Omarchy package-list composition (2026-12-11). The old script called
# hexciri-refresh-pacman and hexciri-pkg-defaults, which do not exist here.
# Reinstall what is actually installed, from the repos already configured.
mapfile -t packages < <(pacman -Qqen)
(( ${#packages[@]} > 0 )) || exit 0
hexciri-update-pacman -S --needed --noconfirm "${packages[@]}"
'''
if NEW4 in s4:
    print("reinstall-pkgs channel helpers: already removed, skipping")
else:
    if s4.count(OLD4) != 1:
        _die("anchor not found exactly once in %s (count %d): channel helpers" % (rel4, s4.count(OLD4)))
    s4 = s4.replace(OLD4, NEW4, 1)
    with open(root + "/" + rel4, "w", encoding="utf-8") as f:
        f.write(s4)
    print("patched: reinstall-pkgs drops refresh-pacman/pkg-defaults/channel logic")
