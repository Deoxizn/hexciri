import sys

fork = sys.argv[1]
target = fork + "/shell/Ui/ToggleSwitch.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    """Replace old (exactly once) with new; skip if already applied."""
    if new == "":
        if old not in text:
            print("%s: already present, skipping" % label)
            return text, 0
    elif new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


REPLACEMENTS = [
    ('  // already above its floor, so nothing about the normal switch changes.\n  property int trackHeight: Math.max(22, Math.round(Style.spacing.controlHeight * 0.55))\n  property int trackWidth: Math.round(trackHeight * 1.9)\n  property int knobSize: Math.max(6, Math.round(trackHeight * 0.72))\n  property int knobInset: Math.max(1, Math.round((trackHeight - knobSize) / 2))\n\n  readonly property int _pad: cursorRing ? cursorPad : 0\n',
     '  // already above its floor, so nothing about the normal switch changes.\n  property int trackHeight: Math.max(22, Math.round(Style.spacing.controlHeight * 0.55))\n  property int trackWidth: Math.round(trackHeight * 1.9)\n  // Derive knobSize from trackHeight - 2 * knobInset so top/bottom/left/right\n  // gaps are always exact integers and the knob never touches the track border\n  // at compact header sizes (e.g. 12–14px trackHeight).\n  property int knobInset: Math.max(\n    Math.ceil(Math.max(track.borderTop, 1)) + 1,\n    Math.round((trackHeight - Math.round(trackHeight * 0.72)) / 2)\n  )\n  property int knobSize: Math.max(4, trackHeight - knobInset * 2)\n\n  readonly property int _pad: cursorRing ? cursorPad : 0\n',
     'ToggleSwitch: exact-integer knob geometry'),
    ('      height: root.knobSize\n      radius: root.rounded ? height / 2 : 0\n      x: root.checked !== root.mirrored ? track.width - width - root.knobInset : root.knobInset\n      anchors.verticalCenter: parent.verticalCenter\n      color: root.checked ? Style.selectedStateColor(root.foreground, root.accent) : Qt.darker(root.foreground, 1.25)\n\n      Behavior on x { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }',
     '      height: root.knobSize\n      radius: root.rounded ? height / 2 : 0\n      x: root.checked !== root.mirrored ? track.width - width - root.knobInset : root.knobInset\n      y: root.knobInset\n      color: root.checked ? Style.selectedStateColor(root.foreground, root.accent) : Qt.darker(root.foreground, 1.25)\n\n      Behavior on x { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }',
     'ToggleSwitch: knob y follows inset, not centering'),
]

try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

applied = 0
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
if 'knobSize: Math.max(4, trackHeight - knobInset * 2)' not in text:
    _die("marker missing after edit: knobSize: Math.max(4, trackHeight - knobInset * 2)")
if 'y: root.knobInset' not in text:
    _die("marker missing after edit: y: root.knobInset")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
