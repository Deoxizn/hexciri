import sys

root = sys.argv[1]
fp = root + "/shell/plugins/dock/AppGrid.qml"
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


edit('    }\n    function onRemovalNeedsTerminal() {\n      if (root.opened) root.close()\n    }\n  }\n\n',
     '    }\n    function onRemovalNeedsTerminal() {\n      if (root.opened) root.close()\n    }\n  }\n\n  // Ctrl+V in the search: this is a key catcher, not a TextInput, so it has\n  // no paste of its own. Super+V is a Hyprland bind and never reaches here.\n  Process {\n    id: pasteProc\n    command: ["wl-paste", "--no-newline"]\n    stdout: StdioCollector {\n      waitForEnd: true\n      onStreamFinished: if (text) root.setFilter(root.filterText + text)\n    }\n  }\n\n',
     'dock paste hunk 1')

edit('            if (root.menuEntry) root.menuEntry = null\n            else if (root.filterText) root.setFilter("")\n            else root.close()\n          } else if (Util.editsFilter(event, root.filterText)) {\n            root.setFilter(Util.editedFilter(event, root.filterText))\n          } else if (Util.readingKey(event) === Qt.Key_Left) {\n',
     '            if (root.menuEntry) root.menuEntry = null\n            else if (root.filterText) root.setFilter("")\n            else root.close()\n          } else if (event.key === Qt.Key_V && (event.modifiers & Qt.ControlModifier)) {\n            if (!pasteProc.running) pasteProc.running = true\n          } else if (Util.editsFilter(event, root.filterText)) {\n            root.setFilter(Util.editedFilter(event, root.filterText))\n          } else if (Util.readingKey(event) === Qt.Key_Left) {\n',
     'dock paste hunk 2')

print("dock paste: %d edits applied" % changed)
