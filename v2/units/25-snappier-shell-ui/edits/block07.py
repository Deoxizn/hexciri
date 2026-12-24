import sys

root = sys.argv[1]
fp = root + "/shell/plugins/bar/widgets/Workspaces.qml"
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


edit('''  // The workspace each monitor shows carries its layout: a square tiles, a
  // circle scrolls, and a triangle floats. Clicking it cycles to the next one,
  // as Super + L does.
  property string activeMode: "dwindle"
  property bool modeStale: false

  function modeGlyph(mode) {
    if (mode === "scrolling") return "󰝥"
''',
     '''  // The workspace each monitor shows carries its layout: a square tiles, an
  // outline square is monocle, a circle scrolls, and a triangle floats.
  // Clicking it cycles to the next one, as Super + L does.
  property string activeMode: "dwindle"
  property bool modeStale: false

  function modeGlyph(mode) {
    if (mode === "monocle") return "\\u25A1"
    if (mode === "scrolling") return "󰝥"
''',
     'Workspaces.qml: monocle outline-square glyph')

print("workspace monocle glyph: %d edits applied" % changed)
