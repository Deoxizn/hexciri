import sys

root = sys.argv[1]
fp = root + "/default/i18n/en/shell.json"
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


edit('  "dock.layoutFloating": "Floating",\n  "dock.layoutScrolling": "Scrolling",\n',
     '  "dock.layoutFloating": "Floating",\n  "dock.layoutMonocle": "Monocle",\n  "dock.layoutScrolling": "Scrolling",\n',
     'shell.json: dock.layoutMonocle label')

import json
json.loads(open(fp, encoding="utf-8").read())

print("dock monocle label: %d edits applied" % changed)
