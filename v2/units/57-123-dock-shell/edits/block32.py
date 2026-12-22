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


edit('bin/hexciri-hyprland-window-close-all',
     '  hyprctl --batch "$batch" >/dev/null\nfi\n\n# Move to the focused monitor\'s first workspace\nhyprctl dispatch \'o.workspaces.focus(1)\' >/dev/null 2>&1 || hyprctl dispatch workspace 1\n\n',
     '  hyprctl --batch "$batch" >/dev/null\nfi\n\n# Let applications begin saving before waiting on the shell. Shutdown gives\n# this command two seconds for both window closure and application exit.\nOMARCHY_SHELL_IPC_TIMEOUT=1s omarchy-shell -q shell hideAll\n\n# Move to the focused monitor\'s first workspace\nhyprctl dispatch \'o.workspaces.focus(1)\' >/dev/null 2>&1 || hyprctl dispatch workspace 1\n\n',
     'bin/hexciri-hyprland-window-close-all hunk 1')

edit('shell/shell.qml',
     '      if (!hidden) console.warn("hide: no live bar widget for:", id)\n      return hidden === true\n    }\n    invokeIfLoaded(id, "close", null)\n    if (!openPanelIds[id]) return true\n    var next = ({})\n    for (var k in openPanelIds) if (k !== id) next[k] = openPanelIds[k]\n    openPanelIds = next\n    return true\n  }\n\n  function isPluginOpen(pluginId) {\n',
     '      if (!hidden) console.warn("hide: no live bar widget for:", id)\n      return hidden === true\n    }\n    delete pendingPayloads[id]\n    invokeIfLoaded(id, "close", null)\n    if (!openPanelIds[id]) return true\n    var next = ({})\n    for (var k in openPanelIds) if (k !== id) next[k] = openPanelIds[k]\n    openPanelIds = next\n    return true\n  }\n\n  function hideAll() {\n    var ids = Object.keys(openPanelIds)\n    for (var i = 0; i < ids.length; i++) shell.hide(ids[i])\n\n    if (shell.bar && typeof shell.bar.closePopouts === "function") {\n      shell.bar.closePopouts()\n    } else if (shell.bar) {\n      var plugins = shell.pluginRegistry.installedPlugins\n      for (var id in plugins) {\n        if (!shell.isBarWidgetPanelPlugin(id)) continue\n        var widgets = typeof shell.bar.moduleWidgets === "function" ? shell.bar.moduleWidgets(id) : []\n        if (!widgets.length) {\n          try {\n            if (shell.isPluginOpen(id)) shell.hide(id)\n          } catch (error) {\n            console.warn("bar widget " + id + " close() threw:", error)\n          }\n          continue\n        }\n        for (var j = 0; j < widgets.length; j++) {\n          var widget = widgets[j]\n          try {\n            if (widget && widget.opened !== false && typeof widget.close === "function") widget.close()\n          } catch (error) {\n            console.warn("bar widget " + id + " close() threw:", error)\n          }\n        }\n      }\n    }\n    // The apps grid is owned by the dock service, not a summoned panel.\n    var dock = shell.firstPartyServiceFor("omarchy.dock")\n    if (dock && typeof dock.closeApps === "function") dock.closeApps()\n  }\n\n  function isPluginOpen(pluginId) {\n',
     'shell/shell.qml hunk 2')

edit('shell/shell.qml',
     '      shell.hide(id)\n    }\n\n    function toggle(id: string, payloadJson: string): void {\n      shell.toggle(id, payloadJson)\n    }\n',
     '      shell.hide(id)\n    }\n\n    function hideAll(): void {\n      shell.hideAll()\n    }\n\n    function toggle(id: string, payloadJson: string): void {\n      shell.toggle(id, payloadJson)\n    }\n',
     'shell/shell.qml hunk 3')

edit('shell/plugins/bar/Bar.qml',
     '    if (activePopout === owner) activePopout = null\n  }\n\n  readonly property bool vertical: position === "left" || position === "right"\n  readonly property int barSize: vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal\n\n',
     '    if (activePopout === owner) activePopout = null\n  }\n\n  function closePopouts() {\n    var popouts = activePopout ? [activePopout] : []\n    for (var i = 0; i < widgetHosts.length; i++) {\n      var host = widgetHosts[i]\n      var widget = host && host.activeItem\n      if (widget && widget.opened === true && popouts.indexOf(widget) === -1) popouts.push(widget)\n    }\n    for (var j = 0; j < popouts.length; j++) {\n      var popout = popouts[j]\n      try {\n        if (popout && typeof popout.close === "function") popout.close()\n      } catch (error) {\n        console.warn("bar popout close() threw:", error)\n      }\n    }\n  }\n\n  readonly property bool vertical: position === "left" || position === "right"\n  readonly property int barSize: vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal\n\n',
     'shell/plugins/bar/Bar.qml hunk 4')

print("23943: %d edits applied" % changed)
