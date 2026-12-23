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


edit('shell/plugins/bar/Bar.qml',
     '        }\n      }\n    }\n\n    Component {\n      id: verticalBar\n',
     '        }\n      }\n    }\n    readonly property bool hideUnderFullscreen: underFullscreen && !dragActive\n\n    Component {\n      id: verticalBar\n',
     'shell/plugins/bar/Bar.qml hunk 1')

edit('shell/plugins/bar/Bar.qml',
     '    // Whether a slot has held it yet. The widget is loaded only then, so it\n    // knows the edge its section grows from before it has a bar.\n    property bool placed: false\n    readonly property bool dragSource: !!owner && owner.dragSource\n    // The edge it grows from, as the slot that last held it says.\n    property string fixedEdge: "center"\n',
     '    // Whether a slot has held it yet. The widget is loaded only then, so it\n    // knows the edge its section grows from before it has a bar.\n    property bool placed: false\n    // True once teardown begins so loaders and deferred callbacks stay idle.\n    property bool destroying: false\n    readonly property bool dragSource: !!owner && owner.dragSource\n    // The edge it grows from, as the slot that last held it says.\n    property string fixedEdge: "center"\n',
     'shell/plugins/bar/Bar.qml hunk 2')

edit('shell/plugins/bar/Bar.qml',
     '      root.registerWidgetHost(host)\n    }\n    Component.onDestruction: {\n      if (pool) pool.removeHost(host)\n      root.unregisterWidgetHost(host)\n    }\n',
     '      root.registerWidgetHost(host)\n    }\n    Component.onDestruction: {\n      destroying = true\n      if (pool) pool.removeHost(host)\n      root.unregisterWidgetHost(host)\n    }\n',
     'shell/plugins/bar/Bar.qml hunk 3')

edit('shell/plugins/bar/Bar.qml',
     '    Timer {\n      id: unplaced\n      interval: 0\n      onTriggered: if (!host.owner) host.placed = false\n    }\n    Connections {\n      target: host.owner\n',
     '    Timer {\n      id: unplaced\n      interval: 0\n      onTriggered: if (!host.destroying && !host.owner) host.placed = false\n    }\n    Connections {\n      target: host.owner\n',
     'shell/plugins/bar/Bar.qml hunk 4')

edit('shell/plugins/bar/Bar.qml',
     '\n    Loader {\n      id: componentLoader\n      active: host.placed && !host.qmlCustom && !host.registered\n      sourceComponent: host.commandCustom ? customCommandModuleComponent : emptyModuleComponent\n      width: host.widgetWidth\n      height: host.widgetHeight\n',
     '\n    Loader {\n      id: componentLoader\n      active: !host.destroying && host.placed && !host.qmlCustom && !host.registered\n      sourceComponent: host.commandCustom ? customCommandModuleComponent : emptyModuleComponent\n      width: host.widgetWidth\n      height: host.widgetHeight\n',
     'shell/plugins/bar/Bar.qml hunk 5')

edit('shell/plugins/bar/Bar.qml',
     '\n    Loader {\n      id: registryLoader\n      active: host.placed && host.registered\n      sourceComponent: host.registered ? host.registryComponent : null\n      width: host.widgetWidth\n      height: host.widgetHeight\n',
     '\n    Loader {\n      id: registryLoader\n      active: !host.destroying && host.placed && host.registered\n      sourceComponent: host.registered ? host.registryComponent : null\n      width: host.widgetWidth\n      height: host.widgetHeight\n',
     'shell/plugins/bar/Bar.qml hunk 6')

edit('shell/plugins/bar/Bar.qml',
     '\n    Loader {\n      id: qmlLoader\n      active: host.placed && host.qmlCustom\n      source: host.qmlCustom ? root.customModuleSource(host.entry) : ""\n      width: host.widgetWidth\n      height: host.widgetHeight\n',
     '\n    Loader {\n      id: qmlLoader\n      active: !host.destroying && host.placed && host.qmlCustom\n      source: host.qmlCustom ? root.customModuleSource(host.entry) : ""\n      width: host.widgetWidth\n      height: host.widgetHeight\n',
     'shell/plugins/bar/Bar.qml hunk 7')

edit('bin/hexciri-hyprland-window-minimize',
     '# workspace, and the dock brings them back.\nif [[ -n ${1:-} ]]; then\n  ADDRESS=$1\n  WORKSPACE=$(hyprctl clients -j | jq -r --arg address "$ADDRESS" \'first(.[] | select(.address == $address) | .workspace.id) // empty\')\nelse\n  read -r ADDRESS WORKSPACE < <(hyprctl activewindow -j | jq -r \'"\\(.address // "") \\(.workspace.id // "")"\')\nfi\n\n[[ -n $ADDRESS && $WORKSPACE =~ ^[0-9]+$ ]] || exit 1\n',
     '# workspace, and the dock brings them back.\nif [[ -n ${1:-} ]]; then\n  ADDRESS=$1\n  read -r WORKSPACE WORKSPACE_NAME < <(hyprctl clients -j | jq -r --arg address "$ADDRESS" \'first(.[] | select(.address == $address) | "\\(.workspace.id // "") \\(.workspace.name // "")") // ""\')\nelse\n  read -r ADDRESS WORKSPACE WORKSPACE_NAME < <(hyprctl activewindow -j | jq -r \'"\\(.address // "") \\(.workspace.id // "") \\(.workspace.name // "")"\')\nfi\n\nif [[ -n $ADDRESS && $WORKSPACE_NAME == "special:minimized" ]]; then\n  ORIGIN=$(hyprctl clients -j | jq -r --arg address "$ADDRESS" \'first(.[] | select(.address == $address) | (.tags // [])[] | select(test("^omarchy-minimized-from-[0-9]+$")) | sub("^omarchy-minimized-from-"; "")) // empty\')\n  if [[ -z $ORIGIN ]]; then\n    ORIGIN=$(hyprctl monitors -j | jq -r \'first(.[] | select(.focused == true) | .activeWorkspace.id | select(. >= 1)) // first(.[] | .activeWorkspace.id | select(. >= 1)) // empty\')\n  fi\n  if [[ -n $ORIGIN ]]; then\n    hyprctl dispatch "hl.dsp.focus({ workspace = \\"$ORIGIN\\" })" >/dev/null\n  fi\n  if jq -e \'any(.[]; (.specialWorkspace.name // "") == "special:minimized")\' <<<"$(hyprctl monitors -j 2>/dev/null || echo \'[]\')" >/dev/null 2>&1; then\n    hyprctl dispatch "hl.dsp.workspace.toggle_special({ name = \\"minimized\\" })" >/dev/null\n  fi\n  exit 0\nfi\n\n[[ -n $ADDRESS && $WORKSPACE =~ ^[0-9]+$ ]] || exit 1\n',
     'bin/hexciri-hyprland-window-minimize hunk 8')

edit('bin/hexciri-hyprland-window-minimize',
     '  end\n  return result\n" >/dev/null\n',
     '  end\n  return result\n" >/dev/null\n\nclose_minimized_special\n',
     'bin/hexciri-hyprland-window-minimize hunk 9')

print("Group C 57-123-dock-shell: %d edits applied" % changed)
