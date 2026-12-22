import sys

root = sys.argv[1]
fp = root + "/shell/plugins/panels/monitor/Panel.qml"

# Same class as brightnessAvailable: the panel assigns the readback to it.
OLD = "  readonly property int brightnessPercent: Math.max(0, brightnessOf(brightnessTarget))\n"
NEW = "  property int brightnessPercent: Math.max(0, brightnessOf(brightnessTarget))\n"

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("brightnessPercent writable: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): brightnessPercent" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: brightnessPercent is a writable property")
