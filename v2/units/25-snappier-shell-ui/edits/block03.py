import sys

root = sys.argv[1]
fp = root + "/shell/plugins/bar/widgets/Tray.qml"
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


edit('\n  Component.onCompleted: {\n    revealProgress = drawerOpen ? 1 : 0\n    refreshRegisteredTrayItems()\n  }\n\n  onDrawerOpenChanged: {\n',
     '\n  Component.onCompleted: {\n    revealProgress = drawerOpen ? 1 : 0\n  }\n\n  onDrawerOpenChanged: {\n',
     'tray fix hunk 1')

print("tray fix: %d edits applied" % changed)
