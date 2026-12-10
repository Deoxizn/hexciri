import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Upstream PR #22264: when desktop entries change (an app is installed,
# upgraded, or removed), the shell's app library runs
# hexciri-theme-set-icons --if-changed, which compares a stamp of the active
# set, theme colors, and selected icon files and returns immediately when
# nothing changed, so newly installed or removed drop-in icons appear or
# clean up live without redrawing on unrelated packages.
#
# Anchors are written against the forked AppLibrary.qml after all 192
# units: root.omarchyPath is still the QML property name (env is
# HEXCIRI_PATH, per unit 191), the debounce Timer post-unit calls
# root.refreshIcons() (the fork's pre-unit `if (!iconIndexScan.running)`
# form was replaced by a later unit), and Component.onCompleted starts
# the two scans with no startupScansStarted flag. The sync wiring goes
# here, not into the icons-sync watcher: its path unit only watches the
# applications dirs, and its service only re-runs theme-set-icons when it
# generated or removed a template, so a drop-in for an app that already
# has a built-in template would never appear via the watcher path.
REPLACEMENTS = [
    # Queue flag for a sync requested while one is running.
    ("shell/services/AppLibrary.qml",
     "  property bool iconRescanQueued: false\n"
     "  property bool desktopEntryRescanQueued: false\n",
     "  property bool iconRescanQueued: false\n"
     "  property bool desktopEntryRescanQueued: false\n"
     "  property bool iconSetSyncQueued: false\n",
     "AppLibrary: iconSetSyncQueued flag",
     None),
    # syncIconSet() next to refreshIcons(): run the --if-changed draw, or
    # queue one more while a draw is running.
    ("shell/services/AppLibrary.qml",
     "  function refreshIcons() {\n"
     "    if (iconIndexScan.running) root.iconRescanQueued = true\n"
     "    else iconIndexScan.running = true\n"
     "  }\n"
     "\n"
     "  function refreshDesktopEntries() {\n",
     "  function refreshIcons() {\n"
     "    if (iconIndexScan.running) root.iconRescanQueued = true\n"
     "    else iconIndexScan.running = true\n"
     "  }\n"
     "\n"
     "  function syncIconSet() {\n"
     "    if (!root.omarchyPath) return\n"
     "    if (iconSetSync.running) root.iconSetSyncQueued = true\n"
     "    else iconSetSync.running = true\n"
     "  }\n"
     "\n"
     "  function refreshDesktopEntries() {\n",
     "AppLibrary: syncIconSet()",
     None),
    # The icon-set sync process, and the debounce now syncs the set as
    # well as rescanning the icons.
    ("shell/services/AppLibrary.qml",
     "  // Coalesces bursts of app-list changes (a package install touches many\n"
     "  // entries) into a single rescan.\n"
     "  Timer {\n"
     "    id: iconIndexDebounce\n"
     "    interval: 750\n"
     "    onTriggered: root.refreshIcons()\n"
     "  }\n",
     "  Process {\n"
     "    id: iconSetSync\n"
     "    command: [root.omarchyPath + \"/bin/hexciri-theme-set-icons\", \"--if-changed\"]\n"
     "    onExited: {\n"
     "      if (root.iconSetSyncQueued) {\n"
     "        root.iconSetSyncQueued = false\n"
     "        running = true\n"
     "      }\n"
     "    }\n"
     "  }\n"
     "\n"
     "  // Coalesces bursts of app-list changes (a package install touches many\n"
     "  // entries) into a single rescan and icon-set sync.\n"
     "  Timer {\n"
     "    id: iconIndexDebounce\n"
     "    interval: 750\n"
     "    onTriggered: {\n"
     "      root.refreshIcons()\n"
     "      root.syncIconSet()\n"
     "    }\n"
     "  }\n",
     "AppLibrary: iconSetSync process and debounce sync",
     None),
    # Sync the set once at startup, alongside the first scans.
    ("shell/services/AppLibrary.qml",
     "  Component.onCompleted: {\n"
     "    desktopEntryScan.running = true\n"
     "    iconIndexScan.running = true\n"
     "  }\n",
     "  Component.onCompleted: {\n"
     "    desktopEntryScan.running = true\n"
     "    iconIndexScan.running = true\n"
     "    root.syncIconSet()\n"
     "  }\n",
     "AppLibrary: sync icon set on startup",
     None),
]

for rel, old, new, label, *rest in REPLACEMENTS:
    done_marker = rest[0] if rest else None
    if done_marker is None:
        done_marker = new
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if done_marker and done_marker in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("drop-in-icons patch: %d file edits applied" % len(changed))
