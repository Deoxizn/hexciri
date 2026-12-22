import sys

root = sys.argv[1]
fp = root + "/shell/plugins/panels/monitor/Panel.qml"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


edit('  readonly property string mirrorPreferredName: Model.mirrorPreferred(displays, mirrorDisplay, liveFocusedMonitor)\n  readonly property string brightnessTarget: brightnessOf(mirrorPreferredName) >= 0 ? mirrorPreferredName : liveFocusedMonitor\n  readonly property int brightnessPercent: Math.max(0, brightnessOf(brightnessTarget))\n  readonly property bool brightnessAvailable: brightnessOf(brightnessTarget) >= 0\n\n  // Carry sub-notch touchpad deltas between wheel events.\n  property real wheelAccumulator: 0\n',
     '  readonly property string mirrorPreferredName: Model.mirrorPreferred(displays, mirrorDisplay, liveFocusedMonitor)\n  readonly property string brightnessTarget: brightnessOf(mirrorPreferredName) >= 0 ? mirrorPreferredName : liveFocusedMonitor\n  readonly property int brightnessPercent: Math.max(0, brightnessOf(brightnessTarget))\n  property bool brightnessAvailable: brightnessOf(brightnessTarget) >= 0\n\n  // Carry sub-notch touchpad deltas between wheel events.\n  property real wheelAccumulator: 0\n',
     'monitor fix hunk 1')

print("monitor fix: %d edits applied" % changed)
