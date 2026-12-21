import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-update"

# mise is gone from Hexciri. Keep mise_updated=1 so the (now dead) retry hint
# never fires; the hint itself is removed with the rest of the mise rows later.
OLD = "  mise_updated=1\n  hexciri-update-mise || mise_updated=0\n"
NEW = "  mise_updated=1\n"

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("mise update call: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): mise call" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: the update no longer runs mise")
print("mise update call: done")
