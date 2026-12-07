import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
OLD = """if hexciri-hw-nvidia-gsp; then
  PACKAGES+=(lib32-nvidia-utils)
elif hexciri-hw-nvidia-without-gsp; then
  PACKAGES+=(lib32-nvidia-580xx-utils)
fi

if (( ${#PACKAGES[@]} > 0 )); then
  hexciri-pkg-add "${PACKAGES[@]}"
fi
"""

NEW = '# lib32-nvidia-580xx-utils is AUR-only (verified 2026-11-28: AUR\n# 580.196.07-1, conflicts lib32-nvidia-utils) and must never ride the\n# pacman call with the repo packages, so it gets its own yay call.\n# Gate: the 580xx driver stack must actually be in use. Hexciri\'s GPU\n# step installs nvidia-580xx-dkms + nvidia-580xx-utils from the AUR on\n# Pascal, so on the machines this is for the 64-bit stack is already\n# installed; a pre-Turing card on the current driver instead gets\n# nothing here, not a lib32 package conflicting with the\n# lib32-nvidia-utils its driver owns.\n# Fall back to the installed NVIDIA driver package when supergfxd\'s Integrated\n# mode has detached the dGPU from PCI. Check nvidia-580xx-utils before\n# nvidia-utils because nvidia-580xx-utils provides nvidia-utils in pacman.\n# Patch 100\'s split stays: lib32-nvidia-580xx-utils is AUR-only and keeps\n# its own yay call, gated on the 580xx stack being installed; nvidia-prime\n# is a repo package, so it rides the pacman call in every branch.\nAUR_PACKAGES=()\nif hexciri-hw-nvidia-gsp; then\n  PACKAGES+=(lib32-nvidia-utils nvidia-prime)\nelif hexciri-hw-nvidia-without-gsp; then\n  if hexciri-pkg-present nvidia-580xx-utils; then\n    AUR_PACKAGES+=(lib32-nvidia-580xx-utils)\n    PACKAGES+=(nvidia-prime)\n  else\n    echo "Skipping lib32-nvidia-580xx-utils: the 580xx driver stack (nvidia-580xx-utils) is not installed on this machine."\n  fi\nelif hexciri-pkg-present nvidia-580xx-utils; then\n  AUR_PACKAGES+=(lib32-nvidia-580xx-utils)\n  PACKAGES+=(nvidia-prime)\nelif hexciri-pkg-present nvidia-utils; then\n  PACKAGES+=(lib32-nvidia-utils nvidia-prime)\nfi\n\nif (( ${#PACKAGES[@]} > 0 )); then\n  hexciri-pkg-add "${PACKAGES[@]}"\nfi\nif (( ${#AUR_PACKAGES[@]} > 0 )); then\n  hexciri-pkg-aur-add "${AUR_PACKAGES[@]}"\nfi\n\n# Integrated mode has the dGPU detached, so games run on the iGPU: say so\n# once, with the way back (upstream #20588). The fork\'s menu row is\n# "Switch to Hybrid GPU", not upstream\'s newer "Switch to dGPU" label,\n# so the hint text names the fork\'s row.\nif grep -Eq \'"mode"[[:space:]]*:[[:space:]]*"Integrated"\' "${HEXCIRI_SUPERGFXD_CONF:-/etc/supergfxd.conf}" 2>/dev/null && hexciri-hw-hybrid-gpu; then\n  echo ""\n  echo "$(hexciri-i18n gpu.integratedActive). $(hexciri-i18n gpu.switchToDgpuHint)"\nfi\n'

REPLACEMENTS = [
    ("bin/hexciri-install-gaming-gpu-lib32",
     OLD,
     NEW,
     "gpu-lib32: lib32-nvidia-580xx-utils -> own pkg-aur-add call, gated on nvidia-580xx-utils installed"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot split %s" % (rel, label), file=sys.stderr)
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
print("lib32-nvidia-580xx-utils patch: %d file edits applied" % len(changed))
