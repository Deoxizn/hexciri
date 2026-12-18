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
    print("patched: %s" % label)


edit('bin/hexciri-hyprland-monitor-layout',
     '# their old places when those are clear.\n#\n',
     "# their old places when those are clear.\n#\n# A laptop's built-in display stays where it is throughout: when it would\n# shift, every monitor shifts back by as much instead. The display panel keeps\n# it at 0x0, so its saved position is the same at every desk and each desk's\n# monitors are saved around it.\n#\n",
     'bin/hexciri-hyprland-monitor-layout hunk 1')

edit('bin/hexciri-hyprland-monitor-layout',
     '      | if piled and ($old | piled | not) then $old else . end\n      | sort_by(if .name == $name then [1, 0]\n          elif .x > .ox or .y > .oy then [0, -(.ox + .oy)]\n          else [2, .ox + .oy] end)\n      | .[] | "\\(.name)=\\(.x)x\\(.y)"\n',
     '      | if piled and ($old | piled | not) then $old else . end\n      | (map(select(.name | test("^(eDP|LVDS|DSI)-")))[0]) as $pin\n      | if $pin then map(.x -= $pin.x - $pin.ox | .y -= $pin.y - $pin.oy) else . end\n      | sort_by(((.ox - $m.x | fabs) + (.oy - $m.y | fabs)) as $far\n        | if .name == $name then [1, 0]\n          elif (.x - .ox) * (.ox - $m.x) > 0 or (.y - .oy) * (.oy - $m.y) > 0 then [0, -$far]\n          else [2, $far] end)\n      | .[] | "\\(.name)=\\(.x)x\\(.y)"\n',
     'bin/hexciri-hyprland-monitor-layout hunk 2')

edit('shell/plugins/panels/monitor/Model.js',
     "\n// Shift the layout so it starts at 0x0, as Hyprland's own does.\nfunction normalizeLayout(rects) {\n  var bounds = layoutBounds(rects)\n  return rects.map(function(rect) {\n    return { name: rect.name, x: rect.x - bounds.x, y: rect.y - bounds.y, w: rect.w, h: rect.h }\n  })\n",
     "\n// A laptop's own panel, by connector name.\nfunction isBuiltIn(name) {\n  return /^(eDP|LVDS|DSI)-/.test(name)\n}\n\n// Shift the layout so the built-in display sits at 0x0. A laptop then saves\n// the same position at every desk, and each desk's displays save theirs\n// around it, negative if need be. With the lid closed (hasBuiltIn, but no\n// built-in display in the layout) the displays stay where they are rather\n// than shifting onto the laptop's spot; a desktop starts at 0x0 as\n// Hyprland's own layout does.\nfunction normalizeLayout(rects, hasBuiltIn) {\n  var builtIn = rects.filter(function(rect) { return isBuiltIn(rect.name) })[0]\n  var anchor = builtIn || (hasBuiltIn ? { x: 0, y: 0 } : layoutBounds(rects))\n  return rects.map(function(rect) {\n    return { name: rect.name, x: rect.x - anchor.x, y: rect.y - anchor.y, w: rect.w, h: rect.h }\n  })\n",
     'shell/plugins/panels/monitor/Model.js hunk 3')

edit('shell/plugins/panels/monitor/Model.js',
     '// Returns the whole layout, normalized, or null when nothing fits.\nfunction dropDisplay(rects, name, x, y, snap) {\n  var all = copyRects(rects)\n',
     '// Returns the whole layout, normalized, or null when nothing fits.\nfunction dropDisplay(rects, name, x, y, snap, hasBuiltIn) {\n  var all = copyRects(rects)\n',
     'shell/plugins/panels/monitor/Model.js hunk 4')

edit('shell/plugins/panels/monitor/Model.js',
     '\n  return normalizeLayout(all.map(function(rect) { return rect.name === name ? best : rect }))\n}\n',
     '\n  return normalizeLayout(all.map(function(rect) { return rect.name === name ? best : rect }), hasBuiltIn)\n}\n',
     'shell/plugins/panels/monitor/Model.js hunk 5')

edit('shell/plugins/panels/monitor/Model.js',
     '// Move a display to one side of all the others, centered along it.\nfunction placeDisplay(rects, name, side) {\n  var all = copyRects(rects)\n',
     '// Move a display to one side of all the others, centered along it.\nfunction placeDisplay(rects, name, side, hasBuiltIn) {\n  var all = copyRects(rects)\n',
     'shell/plugins/panels/monitor/Model.js hunk 6')

edit('shell/plugins/panels/monitor/Model.js',
     '    : { x: centerX, y: bounds.bottom }\n  return dropDisplay(all, name, point.x, point.y, Infinity)\n}\n',
     '    : { x: centerX, y: bounds.bottom }\n  return dropDisplay(all, name, point.x, point.y, Infinity, hasBuiltIn)\n}\n',
     'shell/plugins/panels/monitor/Model.js hunk 7')

edit('shell/plugins/panels/monitor/Model.js',
     '  var name = String((display && display.name) || "")\n  if (/^(eDP|LVDS|DSI)-/.test(name)) return builtInLabel || "Built-in Display"\n  var model = String(display.model || "").trim()\n',
     '  var name = String((display && display.name) || "")\n  if (isBuiltIn(name)) return builtInLabel || "Built-in Display"\n  var model = String(display.model || "").trim()\n',
     'shell/plugins/panels/monitor/Model.js hunk 8')

edit('shell/plugins/panels/monitor/Panel.qml',
     '  property string internalMonitor: ""\n  property string externalMonitor: ""\n',
     '  property string internalMonitor: ""\n  // A laptop, lid open or not: its built-in display anchors the layout.\n  readonly property bool hasBuiltIn: internalMonitor !== ""\n  property string externalMonitor: ""\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 9')

edit('shell/plugins/panels/monitor/Panel.qml',
     '    var rects = next.layout()\n    if (rects && !Model.sameLayout(rects, Model.normalizeLayout(Model.copyRects(layoutRects)))) {\n      pendingRects = rects\n',
     '    var rects = next.layout()\n    if (rects && !Model.sameLayout(rects, Model.normalizeLayout(Model.copyRects(layoutRects), hasBuiltIn))) {\n      pendingRects = rects\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 10')

edit('shell/plugins/panels/monitor/Panel.qml',
     '    var name = current.name\n    applyLayout(function() { return Model.placeDisplay(layoutRects, name, side) })\n  }\n',
     '    var name = current.name\n    applyLayout(function() { return Model.placeDisplay(layoutRects, name, side, hasBuiltIn) })\n  }\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 11')

edit('shell/plugins/panels/monitor/Panel.qml',
     '    var rects = place()\n    if (!rects || Model.sameLayout(rects, Model.normalizeLayout(Model.copyRects(layoutRects)))) return\n    pendingRects = rects\n',
     '    var rects = place()\n    if (!rects || Model.sameLayout(rects, Model.normalizeLayout(Model.copyRects(layoutRects), hasBuiltIn))) return\n    pendingRects = rects\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 12')

edit('shell/plugins/panels/monitor/Panel.qml',
     '            var snap = Style.space(8) / map.ratio\n            if (moved) root.applyLayout(function() { return Model.dropDisplay(root.layoutRects, name, x, y, snap) })\n            else root.selectDisplay(name)\n',
     '            var snap = Style.space(8) / map.ratio\n            if (moved) root.applyLayout(function() { return Model.dropDisplay(root.layoutRects, name, x, y, snap, root.hasBuiltIn) })\n            else root.selectDisplay(name)\n',
     'shell/plugins/panels/monitor/Panel.qml hunk 13')

print("monitor 0x0 and layout: %d edits applied" % changed)
