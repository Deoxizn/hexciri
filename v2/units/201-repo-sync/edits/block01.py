import json
import re
import sys

# Unit 201 menu row (2026-12-10, Devi): "Hexciri repo sync" in Update,
# directly after the "Hexciri" row. It runs `hexciri repo-sync` in a
# floating terminal (same presentation helper as the sibling sync rows),
# so the HEAD short SHA or the up-to-date message is visible. The row is
# owned here, with the command it launches, not in a separate menu unit.

fork = sys.argv[1]
menu = fork + "/default/hexciri/hexciri-menu.jsonc"
KEY = "update.repo-sync"
ANCHOR = "update.hexciri"
LABEL = "Hexciri repo sync"
ACTION = "hexciri-launch-floating-terminal-with-presentation 'hexciri repo-sync'"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(menu, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output, the fork pipeline must run first" % menu)


def key_index(key):
    """Index of the line carrying dotted key `key`, or None. Dies if the
    key occurs more than once: the anchor must be unambiguous."""
    hits = [i for i, l in enumerate(lines) if ('"%s":' % key) in l]
    if len(hits) > 1:
        _die('menu key "%s" occurs %d times, refusing to guess' % (key, len(hits)))
    return hits[0] if hits else None


def parse(raw_lines):
    raw = "\n".join(raw_lines) + "\n"
    stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', raw, flags=re.M)
    stripped = re.sub(r',(\s*[}\]])', r'\1', stripped)
    try:
        return json.loads(stripped)
    except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
        _die("menu jsonc does not parse, shell would show an empty menu: %s" % e)


# Copy the sibling Hexciri row's icon (and icon font) instead of retyping
# a PUA glyph. The row is the same "update Hexciri" family, one action down.
parsed = parse(lines)
sibling = parsed.get(ANCHOR)
if not sibling:
    _die('anchor "%s" not found in menu jsonc' % ANCHOR)
icon = sibling.get("icon")
if not icon:
    _die("sibling row %s has no icon to copy" % ANCHOR)
icon_font = sibling.get("iconFont")
row = '  "%s": {"icon":%s' % (KEY, json.dumps(icon, ensure_ascii=False))
if icon_font:
    row += ',"iconFont":' + json.dumps(icon_font, ensure_ascii=False)
row += ',"label":%s,"action":%s},' % (json.dumps(LABEL, ensure_ascii=False),
                                     json.dumps(ACTION, ensure_ascii=False))

i = key_index(KEY)
if i is not None:
    if lines[i] == row:
        print("menu: %s already present, skipping" % LABEL)
    elif '"hexciri repo-sync"' in lines[i]:
        # Same action, stale icon/format: regenerate in place.
        lines[i] = row
        print("patched: %s row regenerated" % LABEL)
    else:
        _die('row "%s" already present with an unexpected value, refusing to clobber: %s'
             % (KEY, lines[i].strip()))
else:
    a = key_index(ANCHOR)
    if a is None:
        _die('anchor "%s" not found in menu jsonc' % ANCHOR)
    lines[a + 1:a + 1] = [row]
    print("patched: %s row in Update" % LABEL)

with open(menu, "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")

# --- validation: same parse the shell does (MenuModel.js strip + JSON.parse).
with open(menu, encoding="utf-8") as f:
    raw = f.read()
stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', raw, flags=re.M)
stripped = re.sub(r',(\s*[}\]])', r'\1', stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:  # noqa: BLE001
    _die("menu jsonc does not parse after edit, shell would show an empty menu: %s" % e)
for r in ("apps", "appearance", "trigger", "setup", "install", "remove",
          "update", "learn", "system"):
    if r not in parsed:
        _die("menu jsonc missing root entry %s, shell would show an empty menu" % r)
new = parsed.get(KEY)
if not new:
    _die("menu jsonc missing new row %s" % KEY)
if new.get("label") != LABEL:
    _die("repo sync row label is %r, want %r" % (new.get("label"), LABEL))
if new.get("action") != ACTION:
    _die("repo sync row action is %r, want %r" % (new.get("action"), ACTION))
if new.get("icon") != parsed[ANCHOR].get("icon"):
    _die("repo sync row icon does not match sibling %s" % ANCHOR)
# Placement: directly after the Hexciri row, no row in between.
order = list(parsed)
if order.index(KEY) != order.index(ANCHOR) + 1:
    _die("repo sync row is not directly after %s (got index %d, anchor %d)"
         % (ANCHOR, order.index(KEY), order.index(ANCHOR)))
# No duplicate keys: json.loads keeps the last, so count in the raw text.
if raw.count('"%s":' % KEY) != 1:
    _die('menu key "%s" occurs %d times in the file'
         % (KEY, raw.count('"%s":' % KEY)))
print("menu jsonc parses (%d entries), %s is directly after %s"
      % (len(parsed), KEY, ANCHOR))
