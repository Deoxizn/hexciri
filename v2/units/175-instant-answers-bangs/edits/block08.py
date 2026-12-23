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


edit('shell/plugins/dock/AppGrid.qml',
     '  }\n\n  function rebuild() {\n    root.appsStale = false\n    var rows = root.appLibrary ? root.appLibrary.sortedEntries(root.filterText) : []\n    root.apps = rows.map(function(row) { return row.entry })\n',
     '  }\n\n  function rebuild() {\n    // The menu belongs to a cell in the old grid, even if its index survives.\n    root.menuEntry = null\n    root.appsStale = false\n    var rows = root.appLibrary ? root.appLibrary.sortedEntries(root.filterText) : []\n    root.apps = rows.map(function(row) { return row.entry })\n',
     'shell/plugins/dock/AppGrid.qml hunk 1')

edit('shell/plugins/dock/AppGrid.qml',
     '  }\n\n  function select(delta) {\n    if (root.apps.length === 0) return\n    root.selectedIndex = Math.max(0, Math.min(root.apps.length - 1, root.selectedIndex + delta))\n    grid.positionViewAtIndex(root.selectedIndex, GridView.Contain)\n',
     '  }\n\n  function select(delta) {\n    root.menuEntry = null\n    if (root.apps.length === 0) return\n    root.selectedIndex = Math.max(0, Math.min(root.apps.length - 1, root.selectedIndex + delta))\n    grid.positionViewAtIndex(root.selectedIndex, GridView.Contain)\n',
     'shell/plugins/dock/AppGrid.qml hunk 2')

edit('shell/plugins/dock/AppGrid.qml',
     "            cellWidth: root.cellWidth\n            cellHeight: root.cellHeight\n            boundsBehavior: Flickable.StopAtBounds\n\n            // Mouse wheels keep the grid's own scrolling.\n            WheelHandler {\n",
     "            cellWidth: root.cellWidth\n            cellHeight: root.cellHeight\n            boundsBehavior: Flickable.StopAtBounds\n            onContentYChanged: root.menuEntry = null\n\n            // Mouse wheels keep the grid's own scrolling.\n            WheelHandler {\n",
     'shell/plugins/dock/AppGrid.qml hunk 3')

print("Group C 175-instant-answers-bangs: %d edits applied" % changed)
