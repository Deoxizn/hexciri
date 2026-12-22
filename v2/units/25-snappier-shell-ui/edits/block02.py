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


edit('shell/plugins/bar/widgets/Tray.qml',
     'import Quickshell\nimport QtQuick\nimport QtQuick.Controls\nimport QtQuick.Effects\n',
     'import Quickshell\nimport Quickshell.Io\nimport QtQuick\nimport QtQuick.Controls\nimport QtQuick.Effects\n',
     'shell/plugins/bar/widgets/Tray.qml hunk 1')

edit('shell/plugins/bar/widgets/Tray.qml',
     '  implicitWidth: root.vertical ? root.barSize : trayContent.implicitWidth\n  implicitHeight: root.vertical ? trayContent.implicitHeight : root.barSize\n\n  Component.onCompleted: revealProgress = drawerOpen ? 1 : 0\n\n  onDrawerOpenChanged: {\n    revealAnimation.stop()\n',
     '  implicitWidth: root.vertical ? root.barSize : trayContent.implicitWidth\n  implicitHeight: root.vertical ? trayContent.implicitHeight : root.barSize\n\n  Component.onCompleted: {\n    revealProgress = drawerOpen ? 1 : 0\n    refreshRegisteredTrayItems()\n  }\n\n  onDrawerOpenChanged: {\n    revealAnimation.stop()\n',
     'shell/plugins/bar/widgets/Tray.qml hunk 2')

edit('shell/plugins/bar/widgets/TrayModel.js',
     '  return !!item && !item.onlyMenu && String(item.id || "").indexOf("wine-") === 0\n}\n\n// The stretch of the tray section, from `start` and `length` long along the\n// bar, that the drawer\'s clip, from `clipStart` and `clipLength` long, shows:\n// { start, length }, or null while it shows none of it. An empty section\n',
     '  return !!item && !item.onlyMenu && String(item.id || "").indexOf("wine-") === 0\n}\n\n// Quickshell can keep a StatusNotifierItem after the watcher has already\n// dropped it, which happens when an app with two tray items on one connection\n// exits and only the last unregister is signalled. An item whose id or title\n// is absent from the watcher\'s current list is stale.\nfunction itemStillRegistered(item, registered) {\n  if (!registered || registered.length === 0) return true\n  var id = String(item && item.id || "")\n  var title = String(item && (item.title || item.tooltipTitle) || "")\n  for (var i = 0; i < registered.length; i++) {\n    var entry = String(registered[i] || "")\n    if (id && entry.indexOf(id) !== -1) return true\n    if (title && entry.toLowerCase().indexOf(title.toLowerCase()) !== -1) return true\n  }\n  return false\n}\n\nfunction parseRegisteredItems(text) {\n  var matches = String(text || "").match(/"[^"]+"/g) || []\n  var items = []\n  for (var i = 0; i < matches.length; i++) {\n    items.push(matches[i].slice(1, -1))\n  }\n  return items\n}\n\n// The stretch of the tray section, from `start` and `length` long along the\n// bar, that the drawer\'s clip, from `clipStart` and `clipLength` long, shows:\n// { start, length }, or null while it shows none of it. An empty section\n',
     'shell/plugins/bar/widgets/TrayModel.js hunk 3')

print("23858: %d edits applied" % changed)
