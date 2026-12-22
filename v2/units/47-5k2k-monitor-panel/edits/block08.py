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
    print("patched: %s" % label)


edit('  readonly property string mirrorPreferredName: Model.mirrorPreferred(displays, mirrorDisplay, liveFocusedMonitor)\n  readonly property string brightnessTarget: brightnessOf(mirrorPreferredName) >= 0 ? mirrorPreferredName : liveFocusedMonitor\n  property int brightnessPercent: Math.max(0, brightnessOf(brightnessTarget))\n  property bool brightnessAvailable: brightnessOf(brightnessTarget) >= 0\n\n  // Carry sub-notch touchpad deltas between wheel events.\n  property real wheelAccumulator: 0\n',
     '  readonly property string mirrorPreferredName: Model.mirrorPreferred(displays, mirrorDisplay, liveFocusedMonitor)\n  readonly property string brightnessTarget: brightnessOf(mirrorPreferredName) >= 0 ? mirrorPreferredName : liveFocusedMonitor\n  property int brightnessPercent: Math.max(0, brightnessOf(brightnessTarget))\n  readonly property bool brightnessAvailable: brightnessOf(brightnessTarget) >= 0\n\n  // Carry sub-notch touchpad deltas between wheel events.\n  property real wheelAccumulator: 0\n',
     'monitor brightness hunk 1')

edit('  }\n\n  function setScale(name, scale) {\n    runAction(["hexciri-hyprland-monitor-scaling", "--monitor", name, scale])\n  }\n\n  function setResolution(name, resolution) {\n    runAction(["hexciri-hyprland-monitor-resolution", "--monitor", name, resolution])\n  }\n\n',
     '  }\n\n  function setScale(name, scale) {\n    rememberMirrorDisplay(name)\n    runAction(["hexciri-hyprland-monitor-scaling", "--monitor", name, scale])\n  }\n\n  function setResolution(name, resolution) {\n    rememberMirrorDisplay(name)\n    runAction(["hexciri-hyprland-monitor-resolution", "--monitor", name, resolution])\n  }\n\n',
     'monitor brightness hunk 2')

edit('  }\n\n  function setRotation(name, degrees) {\n    runAction(["hexciri-hyprland-monitor-rotate", "--monitor", name, String(degrees)])\n  }\n\n',
     '  }\n\n  function setRotation(name, degrees) {\n    rememberMirrorDisplay(name)\n    runAction(["hexciri-hyprland-monitor-rotate", "--monitor", name, String(degrees)])\n  }\n\n',
     'monitor brightness hunk 3')

edit('    stdout: StdioCollector {\n      waitForEnd: true\n      onStreamFinished: {\n        var lines = String(text || "").split("\\n")\n        var brightness = String(lines[0] || "").trim()\n        root.brightnessAvailable = brightness !== "unavailable" && brightness !== ""\n        var staleBrightness = root.brightnessDragging\n          || setBrightnessProc.running\n          || root.brightnessSetQueued\n          || brightnessThrottle.running\n          || root.readAfterBrightnessWrites !== root.brightnessWrites\n        if (!staleBrightness) {\n          root.brightnessPercent = root.brightnessAvailable ? Math.max(0, Math.min(100, parseInt(brightness, 10))) : 0\n          root.lastWrittenMonitor = ""\n        }\n        root.internalMonitor = String(lines[1] || "").trim()\n        root.externalMonitor = String(lines[2] || "").trim()\n        root.internalEnabled = String(lines[3] || "").trim() !== ""\n',
     '    stdout: StdioCollector {\n      waitForEnd: true\n      onStreamFinished: {\n        // Line 0, the focused display\'s brightness, comes again in the\n        // display list, which brightnessLevels is taken from.\n        var lines = String(text || "").split("\\n")\n        var staleBrightness = root.brightnessDragging\n          || setBrightnessProc.running\n          || root.brightnessSetQueued\n          || brightnessThrottle.running\n          || root.readAfterBrightnessWrites !== root.brightnessWrites\n        if (!staleBrightness) root.lastWrittenMonitor = ""\n        root.internalMonitor = String(lines[1] || "").trim()\n        root.externalMonitor = String(lines[2] || "").trim()\n        root.internalEnabled = String(lines[3] || "").trim() !== ""\n',
     'monitor brightness hunk 4')

print("monitor brightness rework: %d edits applied" % changed)
