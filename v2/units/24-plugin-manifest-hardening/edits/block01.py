import sys

# Upstream #22733 (2026-12-11): a "menu-entries" kind promises entryPoints.menuEntries,
# the JSONC menu file merged into the menu. Unit 24 owns plugin manifest hardening.
root = sys.argv[1]
fp = root + "/bin/hexciri-plugin-validate"

OLD = '''  "menu:menu" \\
'''
NEW = '''  "menu:menu" \\
  "menu-entries:menuEntries" \\
'''

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, menu-entries validation not added" % fp)
    sys.exit(0)

if NEW in s:
    print("plugin validate menu-entries kind: already present, skipping")
elif s.count(OLD) == 1:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: plugin validate knows the menu-entries kind")
else:
    print("ERROR: plugin validate kind table anchor occurs %d times, want exactly 1" % s.count(OLD), file=sys.stderr)
    sys.exit(1)
