import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
OLD_LIB32 = """AUR_PACKAGES=()
if hexciri-hw-nvidia-gsp; then
  PACKAGES+=(lib32-nvidia-utils)
elif hexciri-hw-nvidia-without-gsp; then
  if hexciri-pkg-present nvidia-580xx-utils; then
    AUR_PACKAGES+=(lib32-nvidia-580xx-utils)
  else
    echo "Skipping lib32-nvidia-580xx-utils: the 580xx driver stack (nvidia-580xx-utils) is not installed on this machine."
  fi
fi
"""

NEW_LIB32 = """# Fall back to the installed NVIDIA driver package when supergfxd's Integrated
# mode has detached the dGPU from PCI. Check nvidia-580xx-utils before
# nvidia-utils because nvidia-580xx-utils provides nvidia-utils in pacman.
# Patch 100's split stays: lib32-nvidia-580xx-utils is AUR-only and keeps
# its own yay call, gated on the 580xx stack being installed; nvidia-prime
# is a repo package, so it rides the pacman call in every branch.
AUR_PACKAGES=()
if hexciri-hw-nvidia-gsp; then
  PACKAGES+=(lib32-nvidia-utils nvidia-prime)
elif hexciri-hw-nvidia-without-gsp; then
  if hexciri-pkg-present nvidia-580xx-utils; then
    AUR_PACKAGES+=(lib32-nvidia-580xx-utils)
    PACKAGES+=(nvidia-prime)
  else
    echo "Skipping lib32-nvidia-580xx-utils: the 580xx driver stack (nvidia-580xx-utils) is not installed on this machine."
  fi
elif hexciri-pkg-present nvidia-580xx-utils; then
  AUR_PACKAGES+=(lib32-nvidia-580xx-utils)
  PACKAGES+=(nvidia-prime)
elif hexciri-pkg-present nvidia-utils; then
  PACKAGES+=(lib32-nvidia-utils nvidia-prime)
fi
"""

OLD_LIB32_TAIL = """if (( ${#AUR_PACKAGES[@]} > 0 )); then
  hexciri-pkg-aur-add "${AUR_PACKAGES[@]}"
fi
"""

NEW_LIB32_TAIL = """if (( ${#AUR_PACKAGES[@]} > 0 )); then
  hexciri-pkg-aur-add "${AUR_PACKAGES[@]}"
fi

# Integrated mode has the dGPU detached, so games run on the iGPU: say so
# once, with the way back (upstream #20588). The fork's menu row is
# "Switch to Hybrid GPU", not upstream's newer "Switch to dGPU" label,
# so the hint text names the fork's row.
if grep -Eq '"mode"[[:space:]]*:[[:space:]]*"Integrated"' "${HEXCIRI_SUPERGFXD_CONF:-/etc/supergfxd.conf}" 2>/dev/null && hexciri-hw-hybrid-gpu; then
  echo ""
  echo "$(hexciri-i18n gpu.integratedActive). $(hexciri-i18n gpu.switchToDgpuHint)"
fi
"""

OLD_BNET = """if ! prefix_running; then
  match_dpi_to_monitor_scale
fi

env_args=(
"""

NEW_BNET = """if ! prefix_running; then
  match_dpi_to_monitor_scale
fi

# Integrated mode runs games on the iGPU: a transient hint, once per
# launch, with the way back (upstream #20588).
if grep -Eq '"mode"[[:space:]]*:[[:space:]]*"Integrated"' "${HEXCIRI_SUPERGFXD_CONF:-/etc/supergfxd.conf}" 2>/dev/null && hexciri-hw-hybrid-gpu; then
  hexciri-notification-send --transient -g "" \\
    "$(hexciri-i18n gpu.integratedActive)" \\
    "$(hexciri-i18n gpu.switchToDgpuHint)" </dev/null >/dev/null 2>&1 &
fi

env_args=(
"""

OLD_CLI = """  "gpu.enableDedicated": "Enable dedicated GPU and reboot?",
"""

NEW_CLI = """  "gpu.enableDedicated": "Enable dedicated GPU and reboot?",
  "gpu.integratedActive": "Running on integrated GPU",
  "gpu.switchToDgpuHint": "Switch to Hybrid GPU in Trigger > Hardware for better gaming performance.",
"""

REPLACEMENTS = [
    ("bin/hexciri-install-gaming-gpu-lib32",
     OLD_LIB32,
     NEW_LIB32,
     "gpu-lib32: nvidia-prime + installed-driver fallback (580xx keeps patch 100's AUR call)"),
    ("bin/hexciri-install-gaming-gpu-lib32",
     OLD_LIB32_TAIL,
     NEW_LIB32_TAIL,
     "gpu-lib32: Integrated-mode Switch to Hybrid GPU hint"),
    ("bin/hexciri-launch-battlenet",
     OLD_BNET,
     NEW_BNET,
     "launch-battlenet: transient Integrated-mode hint on launch"),
    ("default/i18n/en/cli.json",
     OLD_CLI,
     NEW_CLI,
     "cli.json: gpu.integratedActive + gpu.switchToDgpuHint keys"),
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

for label in changed:
    print("patched: %s" % label)
print("hybrid-gpu lib32 patch: %d file edits applied" % len(changed))
