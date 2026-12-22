import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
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


edit('shell/plugins/panels/monitor/Model.js',
     '  return ppi >= 50 && ppi <= 600 ? ppi : 0\n}\n\nfunction parseDisplays(raw) {\n  var displays = []\n  try {\n',
     '  return ppi >= 50 && ppi <= 600 ? ppi : 0\n}\n\n// ---- Mirroring ----\n\n// A display\'s part in a mirror: "mirror" when it shows another display\'s\n// picture, "source" when another shows its picture, else "".\nfunction mirrorRole(displays, name) {\n  var role = ""\n  for (var i = 0; i < displays.length; i++) {\n    var display = displays[i]\n    if (!display || !display.enabled || !display.mirrorOf || display.mirrorOf === "none") continue\n    if (display.name === name) return "mirror"\n    if (display.mirrorOf === name) role = "source"\n  }\n  return role\n}\n\n// The display a mirror opens the panel on. Hyprland only focuses a mirror\'s\n// source, so while the focused display is in a mirror it can\'t tell which one\n// is being looked at; the one last changed in the panel can. A focused display\n// outside the mirror, beside a mirror of the user\'s own, is where they are.\n// `saved` is that display, as { name, role } from mirrorRole: the same display\n// while it\'s still in a mirror, else one in the same part, so a mirror on\n// another connector (another dock port, another monitor) still opens on a\n// mirroring display. "" when focus isn\'t in a mirror or nothing was saved.\nfunction mirrorPreferred(displays, saved, focused) {\n  if (!saved || !saved.name || !saved.role || mirrorRole(displays, focused) === "") return ""\n  var standIn = ""\n  for (var i = 0; i < displays.length; i++) {\n    var display = displays[i]\n    if (!display || !display.name) continue\n    var role = mirrorRole(displays, display.name)\n    if (role === "") continue\n    if (display.name === saved.name) return display.name\n    if (!standIn && role === saved.role) standIn = display.name\n  }\n  return standIn\n}\n\nfunction parseDisplays(raw) {\n  var displays = []\n  try {\n',
     'shell/plugins/panels/monitor/Model.js hunk 1')

edit('shell/plugins/panels/monitor/Model.js',
     '    placeDisplay: placeDisplay,\n    sameLayout: sameLayout,\n    displaySpecs: displaySpecs,\n    parseDisplays: parseDisplays\n  }\n}\n',
     '    placeDisplay: placeDisplay,\n    sameLayout: sameLayout,\n    displaySpecs: displaySpecs,\n    mirrorRole: mirrorRole,\n    mirrorPreferred: mirrorPreferred,\n    parseDisplays: parseDisplays\n  }\n}\n',
     'shell/plugins/panels/monitor/Model.js hunk 2')

edit('shell/plugins/panels/monitor/Panel.qml',
     'import QtQuick\nimport QtQuick.Controls\nimport Quickshell\nimport Quickshell.Io\nimport qs.Ui\nimport qs.Commons\n',
     'import QtQuick\nimport QtQuick.Controls\nimport Quickshell\nimport Quickshell.Hyprland\nimport Quickshell.Io\nimport qs.Ui\nimport qs.Commons\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 3')

edit('shell/plugins/panels/monitor/Panel.qml',
     '\n  // manageIpc: false so this panel can own the single IpcHandler the target\n  // permits — needed for the brightness + state methods below.\n  // brightnessPercent and brightnessAvailable are the focused display\'s, which\n  // the bar icon\'s wheel follows; each display\'s own level lives in\n  // brightnessLevels.\n  property int brightnessPercent: 0\n  property bool brightnessAvailable: false\n  property var brightnessLevels: ({})\n  property string backlightDevice: ""\n  property bool backlightDeviceProbed: false\n',
     '\n  // manageIpc: false so this panel can own the single IpcHandler the target\n  // permits — needed for the brightness + state methods below.\n  // Each display\'s own level lives in brightnessLevels. The bar icon\'s wheel\n  // and the brightness IPC move brightnessTarget\'s: while mirrored the display\n  // last changed here, as the panel opens on, unless it can\'t be dimmed (a\n  // projector, a TV), else the focused one.\n  property var brightnessLevels: ({})\n  property string backlightDevice: ""\n  property bool backlightDeviceProbed: false\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 4')

edit('shell/plugins/panels/monitor/Panel.qml',
     '  property string displaysJson: ""\n  property var displays: []\n\n  // The display the panel is showing. Each open starts on the focused one.\n  property string selectedName: ""\n\n  // Carry sub-notch touchpad deltas between wheel events.\n  property real wheelAccumulator: 0\n',
     '  property string displaysJson: ""\n  property var displays: []\n\n  // The display the panel is showing. Each open starts on the focused one, or\n  // while mirrored on the one last changed here.\n  property string selectedName: ""\n\n  // The display last changed here while it was in a mirror, as { name, role },\n  // kept in a state file so every bar\'s panel and a restarted shell agree.\n  property var mirrorDisplay: null\n  // focusedMonitor is only read with the rest of the state, which runs while\n  // the panel is open, so the wheel follows Hyprland\'s own focus instead.\n  readonly property string liveFocusedMonitor: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : focusedMonitor\n  readonly property string mirrorPreferredName: Model.mirrorPreferred(displays, mirrorDisplay, liveFocusedMonitor)\n  readonly property string brightnessTarget: brightnessOf(mirrorPreferredName) >= 0 ? mirrorPreferredName : liveFocusedMonitor\n  readonly property int brightnessPercent: Math.max(0, brightnessOf(brightnessTarget))\n  readonly property bool brightnessAvailable: brightnessOf(brightnessTarget) >= 0\n\n  // Carry sub-notch touchpad deltas between wheel events.\n  property real wheelAccumulator: 0\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 5')

edit('shell/plugins/panels/monitor/Panel.qml',
     '    return list\n  }\n\n  // The shown display: the one picked, else the focused one, else the first.\n  readonly property var current: {\n    var fallback = null\n    for (var i = 0; i < segments.length; i++) {\n      if (segments[i].name === selectedName) return segments[i]\n      if (segments[i].focused && !fallback) fallback = segments[i]\n    }\n    return fallback || (segments.length > 0 ? segments[0] : null)\n  }\n  readonly property int currentIndex: segments.indexOf(current)\n  readonly property int currentBrightness: current ? brightnessOf(current.name) : -1\n',
     '    return list\n  }\n\n  // The shown display: the one picked, else while mirrored the one last\n  // changed, else the focused one, else the first.\n  readonly property var current: {\n    var preferred = null\n    var fallback = null\n    for (var i = 0; i < segments.length; i++) {\n      if (segments[i].name === selectedName) return segments[i]\n      if (segments[i].name === mirrorPreferredName) preferred = segments[i]\n      if (segments[i].focused && !fallback) fallback = segments[i]\n    }\n    return preferred || fallback || (segments.length > 0 ? segments[0] : null)\n  }\n  readonly property int currentIndex: segments.indexOf(current)\n  readonly property int currentBrightness: current ? brightnessOf(current.name) : -1\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 6')

edit('shell/plugins/panels/monitor/Panel.qml',
     '\n  function selectDisplay(name) {\n    root.selectedName = name\n  }\n\n  property string focusSection: ""\n',
     '\n  function selectDisplay(name) {\n    root.selectedName = name\n  }\n\n  // Called for every change made to a display from the panel. The bar icon\'s\n  // wheel moves the display this already points it at, so it stays out.\n  function rememberMirrorDisplay(name) {\n    var role = Model.mirrorRole(displays, name)\n    if (role === "" || (mirrorDisplay && mirrorDisplay.name === name && mirrorDisplay.role === role)) return\n    mirrorDisplay = { name: name, role: role }\n    mirrorDisplayFile.setText(JSON.stringify(mirrorDisplay) + "\\n")\n  }\n\n  property string focusSection: ""\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 7')

edit('shell/plugins/panels/monitor/Panel.qml',
     '    return JSON.stringify({\n      brightness: root.brightnessPercent,\n      brightnessAvailable: root.brightnessAvailable,\n      focusedMonitor: root.focusedMonitor,\n      scale: root.monitorScale,\n      displays: root.displays\n',
     '    return JSON.stringify({\n      brightness: root.brightnessPercent,\n      brightnessAvailable: root.brightnessAvailable,\n      brightnessMonitor: root.brightnessTarget,\n      focusedMonitor: root.focusedMonitor,\n      scale: root.monitorScale,\n      displays: root.displays\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 8')

edit('shell/plugins/panels/monitor/Panel.qml',
     "    if (!stateProc.running) stateProc.running = true\n  }\n\n  // The focused display's brightness, for the bar icon's wheel and IPC.\n  function setBrightness(value) {\n    setDisplayBrightness(root.focusedMonitor, value)\n  }\n\n  // Show a level right away, before the set behind it lands.\n",
     "    if (!stateProc.running) stateProc.running = true\n  }\n\n  // brightnessTarget's brightness, for the bar icon's wheel and IPC.\n  function setBrightness(value) {\n    setDisplayBrightness(root.brightnessTarget, value)\n  }\n\n  // Show a level right away, before the set behind it lands.\n",
     'shell/plugins/panels/monitor/Panel.qml hunk 9')

edit('shell/plugins/panels/monitor/Panel.qml',
     '    for (var key in brightnessLevels) levels[key] = brightnessLevels[key]\n    levels[name] = percent\n    root.brightnessLevels = levels\n    if (name === root.focusedMonitor) root.brightnessPercent = percent\n  }\n\n  function isInternalBacklight(name) {\n',
     '    for (var key in brightnessLevels) levels[key] = brightnessLevels[key]\n    levels[name] = percent\n    root.brightnessLevels = levels\n  }\n\n  function isInternalBacklight(name) {\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 10')

edit('shell/plugins/panels/monitor/Panel.qml',
     '  function adjustBrightness(name, delta) {\n    var level = brightnessOf(name)\n    if (level < 0) return\n    setDisplayBrightness(name, level + delta)\n  }\n\n',
     '  function adjustBrightness(name, delta) {\n    var level = brightnessOf(name)\n    if (level < 0) return\n    rememberMirrorDisplay(name)\n    setDisplayBrightness(name, level + delta)\n  }\n\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 11')

edit('shell/plugins/panels/monitor/Panel.qml',
     '        root.backlightDevice = String(text || "").trim()\n      }\n    }\n  }\n\n  Timer {\n',
     '        root.backlightDevice = String(text || "").trim()\n      }\n    }\n  }\n\n  // Reads only run while the panel is open, so with it closed the wheel would\n  // keep aiming at a remembered mirror display after it\'s unplugged or the\n  // mirror is switched off (a config reload). Once a display is remembered,\n  // read again when the displays change.\n  Connections {\n    target: Hyprland\n    function onRawEvent(event) {\n      if (!root.mirrorDisplay) return\n      var name = event ? String(event.name) : ""\n      if (name !== "configreloaded" && name !== "monitoradded" && name !== "monitorremoved") return\n      if (stateProc.running) root.rereadState = true\n      else root.refresh()\n    }\n  }\n\n  FileView {\n    id: mirrorDisplayFile\n    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/monitors/last-changed-mirror-display.json"\n    watchChanges: true\n    atomicWrites: true\n    printErrors: false\n    onFileChanged: reload()\n    onLoaded: {\n      var saved = null\n      try { saved = JSON.parse(text()) } catch (e) { saved = null }\n      root.mirrorDisplay = saved && typeof saved.name === "string" && (saved.role === "mirror" || saved.role === "source") ? saved : null\n    }\n    onLoadFailed: root.mirrorDisplay = null\n  }\n\n  Timer {\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 12')

print("group D 47-5k2k-monitor-panel: %d edits applied" % changed)
