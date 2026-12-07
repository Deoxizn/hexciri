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

NEW = """# lib32-nvidia-580xx-utils is AUR-only (verified 2026-11-28: AUR
# 580.196.07-1, conflicts lib32-nvidia-utils) and must never ride the
# pacman call with the repo packages, so it gets its own yay call.
# Gate: the 580xx driver stack must actually be in use. Hexciri's GPU
# step installs nvidia-580xx-dkms + nvidia-580xx-utils from the AUR on
# Pascal, so on the machines this is for the 64-bit stack is already
# installed; a pre-Turing card on the current driver instead gets
# nothing here, not a lib32 package conflicting with the
# lib32-nvidia-utils its driver owns.
AUR_PACKAGES=()
if hexciri-hw-nvidia-gsp; then
  PACKAGES+=(lib32-nvidia-utils)
elif hexciri-hw-nvidia-without-gsp; then
  if hexciri-pkg-present nvidia-580xx-utils; then
    AUR_PACKAGES+=(lib32-nvidia-580xx-utils)
  else
    echo "Skipping lib32-nvidia-580xx-utils: the 580xx driver stack (nvidia-580xx-utils) is not installed on this machine."
  fi
fi

if (( ${#PACKAGES[@]} > 0 )); then
  hexciri-pkg-add "${PACKAGES[@]}"
fi
if (( ${#AUR_PACKAGES[@]} > 0 )); then
  hexciri-pkg-aur-add "${AUR_PACKAGES[@]}"
fi
"""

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
