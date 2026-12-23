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


edit('shell/plugins/panels/bluetooth/Model.js',
     '  return []\n}\n\nif (typeof module !== "undefined") {\n  module.exports = {\n    deviceLabel: deviceLabel,\n',
     '  return []\n}\n\nfunction adapterIcon(adapter, connectedCount) {\n  if (!adapter || !adapter.enabled) return "\U000f00b2"\n  if (connectedCount > 0) return "\U000f00b1"\n  return "\U000f00af"\n}\n\nif (typeof module !== "undefined") {\n  module.exports = {\n    deviceLabel: deviceLabel,\n',
     'shell/plugins/panels/bluetooth/Model.js hunk 1')

edit('shell/plugins/panels/bluetooth/Model.js',
     '    pendingAction: pendingAction,\n    withPendingAction: withPendingAction,\n    visibleSections: visibleSections,\n    sectionDevices: sectionDevices\n  }\n}\n',
     '    pendingAction: pendingAction,\n    withPendingAction: withPendingAction,\n    visibleSections: visibleSections,\n    sectionDevices: sectionDevices,\n    adapterIcon: adapterIcon\n  }\n}\n',
     'shell/plugins/panels/bluetooth/Model.js hunk 2')

edit('shell/plugins/panels/bluetooth/Panel.qml',
     '  readonly property var knownDevices: deviceGroups.known || []\n  readonly property var discoveredDevices: deviceGroups.discovered || []\n\n  readonly property string icon: {\n    if (!adapter) return ""\n    if (!adapter.enabled) return "\U000f00b2"\n    if (connectedDevices.length > 0) return "\U000f00b1"\n    return "\U000f00af"\n  }\n\n  property int phraseIndex: 0\n  readonly property var activePhrases: [\n',
     '  readonly property var knownDevices: deviceGroups.known || []\n  readonly property var discoveredDevices: deviceGroups.discovered || []\n\n  readonly property string icon: Model.adapterIcon(adapter, connectedDevices.length)\n\n  property int phraseIndex: 0\n  readonly property var activePhrases: [\n',
     'shell/plugins/panels/bluetooth/Panel.qml hunk 3')

edit('shell/plugins/panels/bluetooth/Panel.qml',
     '    if (selectedIndex < 0) selectedIndex = 0\n  }\n\n  visible: adapter !== null\n  implicitWidth: button.implicitWidth\n  implicitHeight: button.implicitHeight\n\n',
     '    if (selectedIndex < 0) selectedIndex = 0\n  }\n\n  // Keep the unavailable state accessible when BlueZ provides no adapter.\n  implicitWidth: button.implicitWidth\n  implicitHeight: button.implicitHeight\n\n',
     'shell/plugins/panels/bluetooth/Panel.qml hunk 4')

print("Group B 24261+24218: %d edits applied" % changed)
