import os
import sys

root = sys.argv[1]
changed = []
REPLACEMENTS = [
    ("bin/hexciri",
     'GROUP_DESCRIPTIONS[network]="Network status helpers"',
     'GROUP_DESCRIPTIONS[network]="Network, Wi-Fi, and Ethernet controls"',
     "router: network group description (PR #20331)"),
]
for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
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
with open(os.environ["PY_COUNT_FILE"], "w") as f:
    f.write(str(len(changed)))
for label in changed:
    print("patched: %s" % label)
print("network-bluetooth-clis python edits: %d" % len(changed))
