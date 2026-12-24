import json
import sys

root = sys.argv[1]
fp = root + "/default/i18n/en/menu.json"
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


# Upstream #23780: trigger menu row for the power profile picker.
edit('''  "trigger.toggle.crash-capture-off": {
    "label": "Crash Capture Off"
  },
  "trigger.emoji": {
''',
     '''  "trigger.toggle.crash-capture-off": {
    "label": "Crash Capture Off"
  },
  "trigger.power-profile": {
    "label": "Power Profile"
  },
  "trigger.emoji": {
''',
     'menu.json: Power Profile label')

json.loads(open(fp, encoding="utf-8").read())

print("23780 menu label: %d edits applied" % changed)
