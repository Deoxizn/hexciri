import sys

root = sys.argv[1]
fp = root + "/default/i18n/en/cli.json"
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


edit('  "layout.defaultFloating": "Default layout set to floating",\n  "layout.defaultScrolling": "Default layout set to scrolling",\n',
     '  "layout.defaultFloating": "Default layout set to floating",\n  "layout.defaultMonocle": "Default layout set to monocle",\n  "layout.defaultScrolling": "Default layout set to scrolling",\n',
     'cli.json: defaultMonocle string')

edit('  "layout.workspaceFloatingUnsaved": "Workspace layout set to floating but could not be saved",\n  "layout.workspaceScrolling": "Workspace layout set to scrolling",\n',
     '  "layout.workspaceFloatingUnsaved": "Workspace layout set to floating but could not be saved",\n  "layout.workspaceMonocle": "Workspace layout set to monocle",\n  "layout.workspaceMonocleUnsaved": "Workspace layout set to monocle but could not be saved",\n  "layout.workspaceScrolling": "Workspace layout set to scrolling",\n',
     'cli.json: workspaceMonocle strings')

import json
json.loads(open(fp, encoding="utf-8").read())

print("layout monocle strings: %d edits applied" % changed)
