import sys

root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-install-dictation-superwhisper",
     "hexciri-pkg-add superwhisper-bin",
     "hexciri-pkg-repack-add superwhisper-bin",
     "install-dictation-superwhisper: superwhisper-bin -> pkg-repack-add"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot switch %s" % (rel, label), file=sys.stderr)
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
print("superwhisper call-site patch: %d file edits applied" % len(changed))
