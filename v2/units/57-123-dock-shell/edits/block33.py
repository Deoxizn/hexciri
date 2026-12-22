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


edit('shell/plugins/dock/Dock.qml',
     '  }\n\n  function openApps() {\n    appGrid.open()\n  }\n\n  readonly property var pinnedKeys: root.pendingPins || DockModel.pinnedIds(root.dockConfig, root.defaultDockConfig)\n',
     '  }\n\n  function openApps() {\n    if (root.shell) root.shell.hide("omarchy.menu")\n    appGrid.open()\n  }\n\n  function closeApps() {\n    if (appGrid.opened) appGrid.close()\n  }\n\n  readonly property var pinnedKeys: root.pendingPins || DockModel.pinnedIds(root.dockConfig, root.defaultDockConfig)\n',
     'shell/plugins/dock/Dock.qml hunk 1')

edit('shell/plugins/dock/Dock.qml',
     "\n    // The layout commands call this after changing a workspace's mode.\n    function refresh(): void { root.refresh() }\n    function apps(): void { appGrid.toggle() }\n  }\n\n  // An app dragged out of the app grid: the grid holds the pointer and\n",
     "\n    // The layout commands call this after changing a workspace's mode.\n    function refresh(): void { root.refresh() }\n    function apps(): void { appGrid.opened ? appGrid.close() : root.openApps() }\n  }\n\n  // An app dragged out of the app grid: the grid holds the pointer and\n",
     'shell/plugins/dock/Dock.qml hunk 2')

edit('shell/shell.qml',
     '        return shell.summon(shell.pluginRegistry.resolveEnabledId(requestedId), payloadJson)\n      },\n      _hide: function(requestedId) {\n        if (!shell.pluginOwnsTarget(key, requestedId)\n            && !shell.barPluginMayControl(currentManifest(), requestedId)) return false\n        return shell.hide(shell.pluginRegistry.resolveEnabledId(requestedId))\n      },\n',
     '        return shell.summon(shell.pluginRegistry.resolveEnabledId(requestedId), payloadJson)\n      },\n      _hide: function(requestedId) {\n        var dockHidingMenu = requestedId === "omarchy.menu" && shell.pluginOwnsTarget(key, "omarchy.dock")\n        if (!dockHidingMenu && !shell.pluginOwnsTarget(key, requestedId)\n            && !shell.barPluginMayControl(currentManifest(), requestedId)) return false\n        return shell.hide(shell.pluginRegistry.resolveEnabledId(requestedId))\n      },\n',
     'shell/shell.qml hunk 3')

edit('shell/shell.qml',
     '    if (!shell.pluginRegistry.isEnabled(id)) {\n      console.warn("summon: plugin not enabled, not summoning:", id)\n      return false\n    }\n    // Bar widgets take no payload; payloadJson is dropped on this path.\n    if (shell.isBarWidgetPanelPlugin(id)) {\n',
     '    if (!shell.pluginRegistry.isEnabled(id)) {\n      console.warn("summon: plugin not enabled, not summoning:", id)\n      return false\n    }\n    if (id === shell.pluginRegistry.resolveEnabledId("omarchy.menu")) {\n      var dock = shell.firstPartyServiceFor("omarchy.dock")\n      if (dock && typeof dock.closeApps === "function") dock.closeApps()\n    }\n    // Bar widgets take no payload; payloadJson is dropped on this path.\n    if (shell.isBarWidgetPanelPlugin(id)) {\n',
     'shell/shell.qml hunk 4')

print("20844: %d edits applied" % changed)
