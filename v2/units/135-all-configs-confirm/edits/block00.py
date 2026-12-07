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
