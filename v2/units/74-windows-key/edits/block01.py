import json
import re
import sys

fork = sys.argv[1]
menu = fork + "/default/hexciri/hexciri-menu.jsonc"

# Measured 2026-11-27 from the live upstream menu (omacom/omarchy
# quattro, install.windows row): one char, U+F0372. Written from the
# codepoint, never retyped as a literal (patch 78's method).
ICON = chr(0xF0372)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


OLD_KEY = "system.windows-key"
NEW_KEY = "setup.windows-key"
NEW_ROW = ('  "setup.windows-key": {"icon":"' + ICON + '","label":"Windows product key",'
           '"action":"hexciri-launch-floating-terminal-with-presentation hexciri-windows-key"},')
TARGET_ACTION = "hexciri-launch-floating-terminal-with-presentation hexciri-windows-key"

try:
    with open(menu) as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output, patch 02 must be applied first" % menu)


def key_indices(key):
    """All indices of lines carrying dotted key `key`."""
    return [i for i, l in enumerate(lines) if ('"%s":' % key) in l]


old_hits = key_indices(OLD_KEY)
new_hits = key_indices(NEW_KEY)
if len(old_hits) > 1:
    _die('menu key "%s" occurs %d times, refusing to guess' % (OLD_KEY, len(old_hits)))
if len(new_hits) > 1:
    _die('menu key "%s" occurs %d times, refusing to guess' % (NEW_KEY, len(new_hits)))
if old_hits and new_hits:
    _die('both "%s" and "%s" exist: the move already happened halfway, refusing to guess'
         % (OLD_KEY, NEW_KEY))

if new_hits:
    # Row already in Setup (this patch ran before, or the old 74+76+78
    # chain did): only the icon may still need setting.
    tgt_line = lines[new_hits[0]]
    if '"label":"Windows product key"' not in tgt_line and '"label": "Windows product key"' not in tgt_line:
        _die('target row is not the Windows product key row: %r' % tgt_line)
    if TARGET_ACTION not in tgt_line:
        _die('target row action changed: %r' % tgt_line)
    tm = re.search(r'"icon"\s*:\s*"([^"]*)"', tgt_line)
    if not tm:
        _die('target row has no icon field to set: %r' % tgt_line)
    if tm.group(1) == ICON:
        print("menu: Windows product key row already in Setup with icon, skipping")
    elif tm.group(1) != "":
        _die('target row already has a different non-empty icon %r, refusing to overwrite' % tm.group(1))
    else:
        lines[new_hits[0]] = tgt_line[:tm.start(1)] + ICON + tgt_line[tm.end(1):]
        with open(menu, "w") as f:
            f.write("\n".join(lines) + "\n")
        print("patched: Windows product key row icon set to U+F0372")
elif old_hits:
    # Pre-fold tree: old 74 placed the row in System and 76 never moved
    # it. Move it to Setup, with the icon, in one step.
    old_line = lines[old_hits[0]]
    if '"label":"Windows product key"' not in old_line and '"label": "Windows product key"' not in old_line:
        _die('old row is not the Windows product key row: %r' % old_line)
    if TARGET_ACTION not in old_line:
        _die('old row action changed: %r' % old_line)
    setup_hits = [i for i, l in enumerate(lines)
                  if re.search(r'"setup\.[^"]*":', l)]
    if not setup_hits:
        _die('no "setup." rows in the menu: cannot place the moved row')
    last_setup = setup_hits[-1]
    del lines[old_hits[0]]
    if old_hits[0] < last_setup:
        last_setup -= 1
    lines[last_setup + 1:last_setup + 1] = [NEW_ROW]
    with open(menu, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("patched: Windows product key row moved from System to Setup with icon")
else:
    # Fresh tree: place the row directly in Setup, last setup.* row.
    setup_hits = [i for i, l in enumerate(lines)
                  if re.search(r'"setup\.[^"]*":', l)]
    if not setup_hits:
        _die('no "setup." rows in the menu: cannot place the row')
    last_setup = setup_hits[-1]
    lines[last_setup + 1:last_setup + 1] = [NEW_ROW]
    with open(menu, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("patched: Setup > Windows product key row added (U+F0372 icon)")

# --- validation: the jsonc must still parse exactly like the shell parses
# it (patch 02's check). One bad row empties the whole Super+Alt+Space menu.
with open(menu) as f:
    raw = f.read()
stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', raw, flags=re.M)
stripped = re.sub(r',(\s*[\}\]])', r'\1', stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("menu jsonc does not parse, shell would show an empty menu: %s" % e)
for r in ("apps", "appearance", "trigger", "setup", "install", "remove",
          "update", "learn", "system"):
    if r not in parsed:
        _die("menu jsonc missing root entry %s, shell would show an empty menu" % r)
if OLD_KEY in parsed:
    _die("menu jsonc still contains row %s after the move" % OLD_KEY)
if raw.count('"%s":' % OLD_KEY) != 0:
    _die('menu key "%s" still occurs %d times in the file'
         % (OLD_KEY, raw.count('"%s":' % OLD_KEY)))
row = parsed.get(NEW_KEY)
if row is None:
    _die("menu jsonc missing row %s" % NEW_KEY)
if row.get("label") != "Windows product key":
    _die("row label is %r, want 'Windows product key'" % row.get("label"))
if row.get("action") != TARGET_ACTION:
    _die("row action is %r, want %r" % (row.get("action"), TARGET_ACTION))
if row.get("icon") != ICON:
    _die("row icon is %r, want U+F0372" % row.get("icon"))
if raw.count('"%s":' % NEW_KEY) != 1:
    _die('menu key "%s" occurs %d times in the file'
         % (NEW_KEY, raw.count('"%s":' % NEW_KEY)))
# The row must be the LAST setup.* row, and the System neighbours must be
# adjacent (the old row sat between system.lock and system.suspend).
lines = raw.splitlines()
setup_idx = [i for i, l in enumerate(lines) if re.search(r'"setup\.[^"]*":', l)]
new_idx = [i for i, l in enumerate(lines) if ('"%s":' % NEW_KEY) in l]
if new_idx != [setup_idx[-1]]:
    _die("row is not the last setup.* row (setup rows end at line %d, "
         "row at line %d)" % (setup_idx[-1], new_idx[0] if new_idx else -1))
lock = [i for i, l in enumerate(lines) if '"system.lock":' in l]
susp = [i for i, l in enumerate(lines) if '"system.suspend":' in l]
if len(lock) != 1 or len(susp) != 1:
    _die("neighbour rows system.lock / system.suspend not found exactly once")
if susp[0] != lock[0] + 1:
    _die("system.suspend is not directly after system.lock "
         "(lock=%d suspend=%d)" % (lock[0], susp[0]))
print("menu jsonc parses (%d entries, 9 root entries, setup.windows-key last in Setup, icon U+F0372)"
      % len(parsed))
