import json
import sys

root = sys.argv[1]
fp = root + "/default/i18n/en/menu.json"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


edit('''  "install.package": {
    "label": "Package"
  },
''',
     '''  "install.hexciri-pkgs": {
    "label": "Hexciri Pkgs"
  },
  "install.hexciri-pkgs.hyprsm": {
    "label": "hyprsm"
  },
  "install.hexciri-pkgs.hyprcalc": {
    "label": "hyprcalc"
  },
  "install.package": {
    "label": "Package"
  },
''',
     'menu.json: Hexciri Pkgs submenu labels')

json.loads(open(fp, encoding="utf-8").read())

print("hexciri optional package submenu labels: %d edits applied" % changed)
