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


edit('shell/plugins/panels/audio/Model.js',
     '  }\n  if (current && list.indexOf(current) < 0) list.unshift(current)\n  return list\n}\n\nif (typeof module !== "undefined") {\n',
     '  }\n  if (current && list.indexOf(current) < 0) list.unshift(current)\n  return list\n}\n\nfunction findSinkByName(nodes, name) {\n  var target = String(name || "")\n  if (target === "" || !nodes || !nodes.length) return null\n  for (var i = 0; i < nodes.length; i++) {\n    var n = nodes[i]\n    if (n && n.isSink && !n.isStream && String(n.name || "") === target && n.audio)\n      return n\n  }\n  return null\n}\n\nfunction resolveVolumeSink(defaultSink, nodes, volumeSinkName) {\n  var target = String(volumeSinkName || "")\n  if (target === "") return defaultSink || null\n  if (defaultSink && String(defaultSink.name || "") === target) return defaultSink\n  return findSinkByName(nodes, target) || defaultSink || null\n}\n\nfunction isActiveSink(activeSink, node, selectedSinkName) {\n  if (!node) return false\n  if (activeSink) return activeSink.id === node.id\n  var target = String(selectedSinkName || "")\n  return target !== "" && String(node.name || "") === target\n}\n\nif (typeof module !== "undefined") {\n',
     'shell/plugins/panels/audio/Model.js hunk 1')

edit('shell/plugins/panels/audio/Model.js',
     '    streamLabel: streamLabel,\n    streamRepresentsPlayer: streamRepresentsPlayer,\n    isUntypedSource: isUntypedSource,\n    availableDevices: availableDevices\n  }\n}\n',
     '    streamLabel: streamLabel,\n    streamRepresentsPlayer: streamRepresentsPlayer,\n    isUntypedSource: isUntypedSource,\n    availableDevices: availableDevices,\n    findSinkByName: findSinkByName,\n    resolveVolumeSink: resolveVolumeSink,\n    isActiveSink: isActiveSink\n  }\n}\n',
     'shell/plugins/panels/audio/Model.js hunk 2')

edit('shell/plugins/panels/audio/Panel.qml',
     '  // and the output switcher use. Resolving the default (rather than "whatever a\n  // tuning fronts") is what keeps this correct when headphones or HDMI are\n  // selected while a tuning still exists.\n  property string volumeSinkName: ""\n\n  // Carry sub-notch touchpad deltas between wheel events.\n  property real wheelAccumulator: 0\n\n  readonly property var volumeSink: {\n    if (volumeSinkName === "" || !sink) return sink\n    if (volumeSinkName === String(sink.name)) return sink\n    for (var i = 0; i < nodes.length; i++) {\n      var n = nodes[i]\n      if (n && n.isSink && !n.isStream && String(n.name) === volumeSinkName && n.audio)\n        return n\n    }\n    return sink\n  }\n\n  // Re-resolve whenever the selected output changes, and when nodes or links\n  // come and go: a tuning being applied or removed underneath us, or a DSP sink\n',
     '  // and the output switcher use. Resolving the default (rather than "whatever a\n  // tuning fronts") is what keeps this correct when headphones or HDMI are\n  // selected while a tuning still exists.\n  property string selectedSinkName: ""\n  property string volumeSinkName: ""\n\n  // Carry sub-notch touchpad deltas between wheel events.\n  property real wheelAccumulator: 0\n\n  readonly property var volumeSink: Model.resolveVolumeSink(sink, nodes, volumeSinkName)\n\n  // Re-resolve whenever the selected output changes, and when nodes or links\n  // come and go: a tuning being applied or removed underneath us, or a DSP sink\n',
     'shell/plugins/panels/audio/Panel.qml hunk 3')

edit('shell/plugins/panels/audio/Panel.qml',
     '    // sink needs the script.\n    var name = sink ? String(sink.name) : ""\n    if (name.indexOf("alsa_output.") === 0 || name.indexOf("bluez_output.") === 0) {\n      volumeSinkName = name\n      return\n    }\n',
     '    // sink needs the script.\n    var name = sink ? String(sink.name) : ""\n    if (name.indexOf("alsa_output.") === 0 || name.indexOf("bluez_output.") === 0) {\n      selectedSinkName = name\n      volumeSinkName = name\n      return\n    }\n',
     'shell/plugins/panels/audio/Panel.qml hunk 4')

edit('shell/plugins/panels/audio/Panel.qml',
     '                step: 0.05\n                value: root.outputVolume\n                opacity: root.outputMuted ? 0.5 : 1.0\n                enabled: !!root.sink\n\n                onMoved: function(v) { root.setOutputVolume(v) }\n                onRightClicked: root.toggleOutputMute()\n',
     '                step: 0.05\n                value: root.outputVolume\n                opacity: root.outputMuted ? 0.5 : 1.0\n                enabled: root.hasOutput\n\n                onMoved: function(v) { root.setOutputVolume(v) }\n                onRightClicked: root.toggleOutputMute()\n',
     'shell/plugins/panels/audio/Panel.qml hunk 5')

edit('shell/plugins/panels/audio/Panel.qml',
     '    required property var node\n    required property int rowIndex\n\n    readonly property bool isActive: root.sink && node && root.sink.id === node.id\n    hasCursor: root.cursorActive && root.focusSection === "output" && root.selectedIndex === rowIndex\n    onHasCursorChanged: if (hasCursor) root.ensureCursorVisible(sinkRow)\n    current: isActive\n',
     '    required property var node\n    required property int rowIndex\n\n    readonly property bool isActive: Model.isActiveSink(root.sink, node, root.selectedSinkName)\n    hasCursor: root.cursorActive && root.focusSection === "output" && root.selectedIndex === rowIndex\n    onHasCursorChanged: if (hasCursor) root.ensureCursorVisible(sinkRow)\n    current: isActive\n',
     'shell/plugins/panels/audio/Panel.qml hunk 6')

print("Group B 24263: %d edits applied" % changed)
