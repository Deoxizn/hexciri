import sys

root = sys.argv[1]
fp = root + "/default/hypr/bindings/utilities.lua"

# Upstream #19439: the power key also wakes the lock and can be the fingerprint
# reader, so a locked bind left the system menu open behind the lock.
OLD = 'o.bind("XF86PowerOff", "Power menu", { menu = "system" }, { locked = true })\n'
NEW = """-- Not locked: a locked session hides the menu until unlock, and the key
-- doubles as the fingerprint reader on Macs and some laptops, so a press
-- to wake the lock and unlock with a finger left the menu open behind it.
o.bind("XF86PowerOff", "Power menu", { menu = "system" })
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("power key unlocked bind: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): power key" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: power key no longer opens the system menu behind the lock")
print("power key: done")
