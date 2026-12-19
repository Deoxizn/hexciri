import sys

root = sys.argv[1]
fp = root + "/shell/plugins/bar/widgets/Tray.qml"

# Upstream #23505: a fractional reveal extent made the pinned icons shift by a
# subpixel as the drawer animated. Round it to whole pixels.
OLD = "  readonly property real revealExtent: drawerExtent * revealProgress\n"
NEW = "  readonly property int revealExtent: Math.round(drawerExtent * revealProgress)\n"

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("tray reveal extent: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): tray reveal" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: tray reveal extent is whole pixels")
print("tray reveal: done")
