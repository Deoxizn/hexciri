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


edit('shell/plugins/bar/widgets/Workspaces.qml',
     '    modeProc.running = true\n  }\n\n  function refresh() {\n    root.modeCache = ({})\n    root.modeGeneration++\n    readMode()\n  }\n\n',
     '    modeProc.running = true\n  }\n\n  function syncHyprland() {\n    Hyprland.refreshMonitors()\n    Hyprland.refreshWorkspaces()\n    Hyprland.refreshToplevels()\n  }\n\n  function refresh() {\n    root.modeCache = ({})\n    root.modeGeneration++\n    root.syncHyprland()\n    readMode()\n  }\n\n',
     'shell/plugins/bar/widgets/Workspaces.qml hunk 1')

edit('shell/plugins/bar/widgets/Workspaces.qml',
     '      // bar shares what Hyprland answers, so one asks after a plain switch.\n      var switched = name === "workspacev2" && root.monitor !== null && root.monitor.focused\n      if (switched || name === "moveworkspacev2" || name === "changeworkspaceid") {\n        Hyprland.refreshMonitors()\n        Hyprland.refreshWorkspaces()\n      }\n    }\n  }\n',
     '      // bar shares what Hyprland answers, so one asks after a plain switch.\n      var switched = name === "workspacev2" && root.monitor !== null && root.monitor.focused\n      if (switched || name === "moveworkspacev2" || name === "changeworkspaceid") {\n        root.syncHyprland()\n      }\n    }\n  }\n',
     'shell/plugins/bar/widgets/Workspaces.qml hunk 2')

print("Group C 25-snappier-shell-ui: %d edits applied" % changed)
