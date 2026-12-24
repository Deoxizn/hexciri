import sys

root = sys.argv[1]
fp = root + "/shell/Commons/qmldir"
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


edit('singleton InputMethodState 1.0 InputMethodState.qml\nsingleton Style 1.0 Style.qml\n',
     'singleton InputMethodState 1.0 InputMethodState.qml\nsingleton OsdState 1.0 OsdState.qml\nsingleton Style 1.0 Style.qml\n',
     'Commons/qmldir: register OsdState')

print("Commons qmldir OsdState: %d edits applied" % changed)
