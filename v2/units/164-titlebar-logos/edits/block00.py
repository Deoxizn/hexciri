import sys

root = sys.argv[1]
changed = []

OLD_FOOT_ICON = """Icon=foot
"""

NEW_FOOT_ICON = """Icon=foot
X-Hexciri-Titlebar-Icon=hexciri-terminal-logo
"""

REPLACEMENTS = [
    ("applications/foot.desktop",
     OLD_FOOT_ICON, NEW_FOOT_ICON,
     "foot.desktop: X-Hexciri-Titlebar-Icon=hexciri-terminal-logo"),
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
print("foot.desktop edit: %d file edits applied" % len(changed))
