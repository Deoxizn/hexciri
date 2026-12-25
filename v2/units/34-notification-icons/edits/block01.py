import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


# Port of upstream PR #24367: resolve notification icons by desktop entry Name=.
edit("shell/plugins/notifications/Icons.js",
     "function candidates(row) {\n",
     '''// Exact case-insensitive desktop entry Name= match, for apps like Claude or
// Codex whose app name differs from their desktop file ID and StartupWMClass
// (which DesktopEntries.heuristicLookup does not match).
function entryByName(entries, name) {
  var target = String(name || "").trim().toLowerCase()
  if (!target || !entries) return null
  for (var i = 0; i < entries.length; i++) {
    var entry = entries[i]
    if (entry && entry.icon && String(entry.name || "").trim().toLowerCase() === target)
      return entry
  }
  return null
}

function candidates(row) {
''',
     "Icons.js adds entryByName")

edit("shell/plugins/notifications/Toast.qml",
     "          var appsRevision = DesktopEntries.applications.values.length\n          var want = Icons.candidates(card.row)\n          var found = [sent,\n            firstOf(want.themed, function(name) { return thumb.entryIcon(name) }),\n            firstOf(want.entries, function(name) {\n              var entry = DesktopEntries.heuristicLookup(name)\n              return entry ? thumb.entryIcon(entry.icon) : \"\"\n            })]",
     "          var apps = DesktopEntries.applications.values || []\n          var want = Icons.candidates(card.row)\n          var found = [sent,\n            firstOf(want.themed, function(name) { return thumb.entryIcon(name) }),\n            firstOf(want.entries, function(name) {\n              var entry = DesktopEntries.heuristicLookup(name) || Icons.entryByName(apps, name)\n              return entry ? thumb.entryIcon(entry.icon) : \"\"\n            })]",
     "Toast.qml resolves icons by desktop entry Name=")

print("notification-icons-by-name: %d edits applied" % changed)