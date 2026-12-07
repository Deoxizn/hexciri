import sys

fork = sys.argv[1]
target = fork + "/shell/Ui/ToggleSwitch.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
old_prop = "  property color accent: Commons.Color.accent\n"
new_prop = old_prop + "  property color checkedKnobColor: Style.selectedStateColor(foreground, accent)\n"
if "checkedKnobColor" in text and new_prop in text:
    print("ToggleSwitch: checkedKnobColor already present, skipping")
elif text.count(old_prop) != 1:
    _die("ToggleSwitch accent anchor occurs %d times, want exactly 1" % text.count(old_prop))
else:
    text = text.replace(old_prop, new_prop, 1)
    applied += 1
old_knob = "      color: root.checked ? Style.selectedStateColor(root.foreground, root.accent) : Qt.darker(root.foreground, 1.25)\n"
new_knob = "      color: root.checked ? root.checkedKnobColor : Qt.darker(root.foreground, 1.25)\n"
if new_knob in text:
    print("ToggleSwitch: knob already uses checkedKnobColor, skipping")
elif text.count(old_knob) != 1:
    _die("ToggleSwitch knob anchor occurs %d times, want exactly 1" % text.count(old_knob))
else:
    text = text.replace(old_knob, new_knob, 1)
    applied += 1
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (checkedKnobColor)" % target)
