import json
import re
import sys

root = sys.argv[1]
changed = 0


def edit(rel, old, new, label):
    global changed
    path = root + "/" + rel
    with open(path, encoding="utf-8") as f:
        s = f.read()
    if new in s:
        print("%s: already present, skipping" % label)
        return s
    if s.count(old) != 1:
        sys.exit("ERROR: %s anchor occurs %d times, want 1: %s" % (rel, s.count(old), label))
    s = s.replace(old, new, 1)
    with open(path, "w", encoding="utf-8") as f:
        f.write(s)
    changed += 1
    print("patched: %s" % label)
    return s


menu_rel = "default/hexciri/hexciri-menu.jsonc"
menu = edit(
    menu_rel,
    '  "appearance.icons": {"icon":"󰠱","label":"Icons","action":"icons=$(hexciri-icons-switcher); [[ -n $icons ]] && hexciri-icons-set \\"$icons\\""},\n',
    '  "appearance.icons": {"icon":"󰠱","label":"Icons","action":"icons=$(hexciri-icons-switcher); [[ -n $icons ]] && hexciri-icons-set \\"$icons\\""},\n'
    '  "appearance.cursor": {"icon":"󰍽","label":"Cursor","provider":{"command":"hexciri-cursors menu","action":"hexciri-cursors set","icon":"󰍽","volatile":true}},\n',
    "menu jsonc: Appearance > Cursor provider",
)
# Same JSONC strip the shell/menu uses: full-line comments and trailing commas.
_stripped = re.sub(r"^\s*//[^\n]*(\n|$)", "", menu, flags=re.MULTILINE)
_stripped = re.sub(r",(\s*[}\]])", r"\1", _stripped)
_parsed = json.loads(_stripped)
if "appearance.cursor" not in _parsed:
    sys.exit("ERROR: appearance.cursor missing after menu edit")

i18n_rel = "default/i18n/en/menu.json"
i18n = edit(
    i18n_rel,
    '  "appearance.icons": {\n    "label": "Icons"\n  },\n',
    '  "appearance.icons": {\n    "label": "Icons"\n  },\n'
    '  "appearance.cursor": {\n    "label": "Cursor"\n  },\n',
    "en menu.json: Cursor label",
)
json.loads(i18n)

print("cursor menu integration: %d edits applied" % changed)
