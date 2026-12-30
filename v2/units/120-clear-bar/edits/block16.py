import sys

root = sys.argv[1]

fp = root + "/shell/plugins/bar/Bar.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = """    function metadataFor(id) { return null }
  }
"""
new1 = """    function metadataFor(id) { return null }
  }
  // Skip Qt's nameless placeholder screen and Hyprland's virtual FALLBACK
  // output so bar panels and periodic widgets (e.g. the clock) do not render
  // when no real monitor is connected.
  readonly property var realScreens: BarModel.realScreens(Quickshell.screens)
"""
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    sys.exit("ERROR: Bar.qml metadataFor anchor not found")

old2 = "    var screens = Quickshell.screens\n"
new2 = "    var screens = root.realScreens\n"
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    sys.exit("ERROR: Bar.qml screenBarSizes anchor not found")

old3 = "    model: Quickshell.screens\n"
new3 = "    model: root.realScreens\n"
count = s.count(old3)
if count == 4:
    s = s.replace(old3, new3)
else:
    sys.exit("ERROR: Bar.qml Variants anchor not found (count %d)" % count)

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: Bar.qml uses realScreens (#25022)")

fp = root + "/shell/plugins/bar/BarModel.js"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old4 = "function pickDrawnSlot(slots) {\n"
new4 = """// With every monitor unplugged, Qt substitutes a nameless placeholder screen
// and Hyprland creates a virtual 1920x1080 FALLBACK output. Building bar
// surfaces on either keeps periodic widgets like the bar clock repainting on
// an output that does not exist, waking a runtime-suspended GPU.
function isRealScreen(screen) {
  if (!screen || !screen.name || screen.name === "FALLBACK") return false
  return screen.width > 0 && screen.height > 0
}

function realScreens(screens) {
  return (screens || []).filter(isRealScreen)
}

function pickDrawnSlot(slots) {
"""
if old4 in s:
    s = s.replace(old4, new4, 1)
else:
    sys.exit("ERROR: BarModel.js pickDrawnSlot anchor not found")

old5 = "    isDrawnSlot: isDrawnSlot,\n"
new5 = "    isDrawnSlot: isDrawnSlot,\n    isRealScreen: isRealScreen,\n"
if old5 in s:
    s = s.replace(old5, new5, 1)
else:
    sys.exit("ERROR: BarModel.js exports anchor not found")

old6 = "    pickDrawnSlot: pickDrawnSlot,\n"
new6 = "    pickDrawnSlot: pickDrawnSlot,\n    realScreens: realScreens,\n"
if old6 in s:
    s = s.replace(old6, new6, 1)
else:
    sys.exit("ERROR: BarModel.js realScreens export anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: BarModel.js adds realScreens (#25022)")
