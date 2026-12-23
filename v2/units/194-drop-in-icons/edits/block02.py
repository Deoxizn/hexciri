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


edit('shell/services/AppLibrary.qml',
     '  property var baseSearchTerms: ({})\n  // Desktop id -> X-Hexciri-Dock-Click, which Quickshell doesn\'t parse.\n  property var dockClickModes: ({})\n\n  // Maps an icon name to a file on disk (e.g. "omacut" -> ".../apps/omacut.svg").\n  // Used as a fallback for icons that Qt\'s themed lookup misses because they were\n',
     '  property var baseSearchTerms: ({})\n  // Desktop id -> X-Hexciri-Dock-Click, which Quickshell doesn\'t parse.\n  property var dockClickModes: ({})\n  // Desktop ids whose entry sets StartupNotify=false.\n  property var noStartupNotifyEntryIds: ({})\n\n  // Maps an icon name to a file on disk (e.g. "omacut" -> ".../apps/omacut.svg").\n  // Used as a fallback for icons that Qt\'s themed lookup misses because they were\n',
     'shell/services/AppLibrary.qml hunk 1')

edit('shell/services/AppLibrary.qml',
     '\n  function dockClickMode(desktopId) {\n    return root.dockClickModes[root.normalizeDesktopId(desktopId)] || ""\n  }\n\n  function iconIndexScanCommand() {\n',
     '\n  function dockClickMode(desktopId) {\n    return root.dockClickModes[root.normalizeDesktopId(desktopId)] || ""\n  }\n\n  function skipsLaunchFeedback(desktopId) {\n    return root.noStartupNotifyEntryIds[root.normalizeDesktopId(desktopId)] === true\n  }\n\n  function iconIndexScanCommand() {\n',
     'shell/services/AppLibrary.qml hunk 2')

print("Group C 194-drop-in-icons: %d edits applied" % changed)
