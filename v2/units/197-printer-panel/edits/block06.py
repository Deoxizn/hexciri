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


edit('shell/shell.qml',
     'import "plugins/bar"\nimport "services"\nimport "services/AuthServiceStore.js" as AuthServiceStore\n\nShellRoot {\n  id: shell\n',
     'import "plugins/bar"\nimport "services"\nimport "services/AuthServiceStore.js" as AuthServiceStore\nimport "Commons/ShellConfigModel.js" as ShellConfigModel\n\nShellRoot {\n  id: shell\n',
     'shell/shell.qml hunk 1')

print("Group C 197-printer-panel: %d edits applied" % changed)
