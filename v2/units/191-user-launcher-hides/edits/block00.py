import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Upstream PR #22661: let users hide launchers with their own
# launcher.hides. The app launcher hid the desktop ids in Hexciri's
# shipped default/hexciri/launcher.hides, but there was no list of your
# own. AppLibrary now also reads ~/.config/hexciri/launcher.hides (one
# id per line, with or without .desktop) and hides an entry named in
# either list. The user's ids live in their own map, and the file is
# watched live, so creating, editing or deleting it takes effect at
# once with no shell restart. Both files are parsed by the new
# AppSearch.hiddenIds(), which skips blank lines and lines starting
# with #.
#
# Anchors are written against the forked text after all 190 units:
# omarchyPath stays omarchyPath (env is HEXCIRI_PATH), the shipped
# FileView already points at default/hexciri/launcher.hides, and
# root.home exists (readonly property string home). PR #21303 is NOT
# ported in Hexciri, so isHiddenEntry() still has the two-condition
# form and this port lands cleanly. The fork carries no test/ or
# manual/, so the PR's test and manual hunks have nowhere to land.
REPLACEMENTS = [
    # AppSearch.hiddenIds(): the shared launcher.hides parser. Lands
    # between sortedEntries and the module.exports guard.
    ("shell/services/AppSearch.js",
     "  return rows\n"
     "}\n"
     "\n"
     "if (typeof module !== \"undefined\") {\n",
     "  return rows\n"
     "}\n"
     "\n"
     "// A launcher.hides file lists one desktop id per line, with or without its\n"
     "// .desktop suffix. Blank lines and lines starting with # are skipped.\n"
     "function hiddenIds(rawText) {\n"
     "  var ids = {}\n"
     "  var lines = String(rawText || \"\").split(/\\n/)\n"
     "  for (var i = 0; i < lines.length; i++) {\n"
     "    var id = lines[i].trim()\n"
     "    if (id.charAt(0) === \"#\") continue\n"
     "    if (id.slice(-8) === \".desktop\") id = id.slice(0, -8)\n"
     "    if (id.length > 0) ids[id] = true\n"
     "  }\n"
     "  return ids\n"
     "}\n"
     "\n"
     "if (typeof module !== \"undefined\") {\n",
     "AppSearch: hiddenIds() parser",
     None),
    # Export hiddenIds so the test harness and AppLibrary can use it.
    ("shell/services/AppSearch.js",
     "    fuzzyScore: fuzzyScore,\n"
     "    sortedEntries: sortedEntries\n",
     "    fuzzyScore: fuzzyScore,\n"
     "    hiddenIds: hiddenIds,\n"
     "    sortedEntries: sortedEntries\n",
     "AppSearch: export hiddenIds",
     None),
    # The user's own hide map, separate from the shipped list so neither
    # overwrites the other.
    ("shell/services/AppLibrary.qml",
     "  property var configuredHiddenEntryIds: ({})\n",
     "  property var configuredHiddenEntryIds: ({})\n"
     "  // Ids from the user's own ~/.config/hexciri/launcher.hides, added to the ones\n"
     "  // Hexciri hides.\n"
     "  property var userHiddenEntryIds: ({})\n",
     "AppLibrary: userHiddenEntryIds property",
     None),
    # A user's explicit hide wins alongside both existing conditions.
    ("shell/services/AppLibrary.qml",
     "    return root.configuredHiddenEntryIds[id] === true || root.desktopHiddenEntryIds[id] === true\n",
     "    return root.configuredHiddenEntryIds[id] === true || root.userHiddenEntryIds[id] === true\n"
     "      || root.desktopHiddenEntryIds[id] === true\n",
     "AppLibrary: isHiddenEntry checks user hides",
     None),
    # Both hide loaders go through the shared parser. The shipped list
    # has no comments or blank lines, so the refactor changes nothing
    # for it (normalizeDesktopId is trim + strip .desktop; hiddenIds
    # adds comment/blank skipping). normalizeDesktopId stays: the
    # desktop-entry scan and dock-click lookup still use it.
    ("shell/services/AppLibrary.qml",
     "  function loadConfiguredHides(rawText) {\n"
     "    var next = ({})\n"
     "    var lines = String(rawText || \"\").split(/\\n/)\n"
     "    for (var i = 0; i < lines.length; i++) {\n"
     "      var id = root.normalizeDesktopId(lines[i])\n"
     "      if (id.length > 0) next[id] = true\n"
     "    }\n"
     "    root.configuredHiddenEntryIds = next\n"
     "    root.appsChanged()\n"
     "  }\n",
     "  function loadConfiguredHides(rawText) {\n"
     "    root.configuredHiddenEntryIds = AppSearch.hiddenIds(rawText)\n"
     "    root.appsChanged()\n"
     "  }\n"
     "\n"
     "  function loadUserHides(rawText) {\n"
     "    root.userHiddenEntryIds = AppSearch.hiddenIds(rawText)\n"
     "    root.appsChanged()\n"
     "  }\n",
     "AppLibrary: loadConfiguredHides/loadUserHides via hiddenIds",
     None),
    # Watch the user's file. Absent by default; the watch picks it up
    # when it is created. Path is ~/.config/hexciri/launcher.hides
    # (upstream: ~/.config/omarchy/launcher.hides).
    ("shell/services/AppLibrary.qml",
     "  FileView {\n"
     "    path: root.omarchyPath + \"/default/hexciri/launcher.hides\"\n"
     "    watchChanges: true\n"
     "    printErrors: false\n"
     "    onLoaded: root.loadConfiguredHides(text())\n"
     "    onFileChanged: reload()\n"
     "    onLoadFailed: root.loadConfiguredHides(\"\")\n"
     "  }\n",
     "  FileView {\n"
     "    path: root.omarchyPath + \"/default/hexciri/launcher.hides\"\n"
     "    watchChanges: true\n"
     "    printErrors: false\n"
     "    onLoaded: root.loadConfiguredHides(text())\n"
     "    onFileChanged: reload()\n"
     "    onLoadFailed: root.loadConfiguredHides(\"\")\n"
     "  }\n"
     "\n"
     "  // Absent by default; the watch picks the file up when it is created.\n"
     "  FileView {\n"
     "    path: root.home + \"/.config/hexciri/launcher.hides\"\n"
     "    watchChanges: true\n"
     "    printErrors: false\n"
     "    onLoaded: root.loadUserHides(text())\n"
     "    onFileChanged: reload()\n"
     "    onLoadFailed: root.loadUserHides(\"\")\n"
     "  }\n",
     "AppLibrary: FileView watches ~/.config/hexciri/launcher.hides",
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
print("user-launcher-hides patch: %d file edits applied" % len(changed))
