import sys

root = sys.argv[1]
fp = root + "/shell/plugins/bar/Bar.qml"

# Upstream #23053: a widget's double-click propagates to the center gesture
# area and cycled the bar background (clear/glassy/opaque), which then got
# saved to shell.json. Only a double-click that actually pressed the empty
# center space should cycle.
OLD = """    onDoubleClicked: function(mouse) {
      if (suppressClick) {
        suppressClick = false
        return
      }
      if (mouse.button === Qt.LeftButton) {
        root.cycleBackground()
"""
NEW = """    onDoubleClicked: function(mouse) {
      // A double-click propagated by a widget did not press this area.
      if (!gestureArea.pressed) return
      if (suppressClick) {
        suppressClick = false
        return
      }
      if (mouse.button === Qt.LeftButton) {
        root.cycleBackground()
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("bar double-click guard: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): bar double-click guard" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    s = s.replace(OLD, NEW, 1)
    with open(fp, "w") as f:
        f.write(s)
    print("patched: center gesture area ignores propagated double-clicks")
print("bar double-click: done")
