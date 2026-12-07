import json
import re
import sys

fork = sys.argv[1]
menu = fork + "/default/hexciri/hexciri-menu.jsonc"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(menu) as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output, patch 02 must be applied first" % menu)


def key_index(key):
    """Index of the line carrying dotted key `key`, or None. Dies if the
    key occurs more than once: the anchor must be unambiguous."""
    hits = [i for i, l in enumerate(lines) if ('"%s":' % key) in l]
    if len(hits) > 1:
        _die('menu key "%s" occurs %d times, refusing to guess' % (key, len(hits)))
    return hits[0] if hits else None


OLD_KEYS = ["update.config", "update.config.hyprland", "update.config.hyprsunset",
            "update.config.tmux", "update.config.shell"]
NEW_PARENT = "setup.config.factory-reset"
NEW_KEYS = [NEW_PARENT, NEW_PARENT + ".hyprland", NEW_PARENT + ".hyprsunset",
            NEW_PARENT + ".tmux", NEW_PARENT + ".shell", NEW_PARENT + ".all"]
# Expected actions of the four moved rows, unchanged by the move.
EXPECTED_ACTIONS = {
    NEW_PARENT + ".hyprland": "hexciri-launch-floating-terminal-with-presentation hexciri-refresh-hyprland",
    NEW_PARENT + ".hyprsunset": "hexciri-launch-floating-terminal-with-presentation hexciri-refresh-hyprsunset",
    NEW_PARENT + ".tmux": "hexciri-launch-floating-terminal-with-presentation hexciri-refresh-tmux",
    NEW_PARENT + ".shell": "hexciri-launch-floating-terminal-with-presentation hexciri-refresh-shell",
}
ALL_ROW = ('  "setup.config.factory-reset.all": {"icon":"","label":"All configs",'
           '"action":"hexciri-launch-floating-terminal-with-presentation hexciri-reinstall-configs"},')

old_idx = {k: key_index(k) for k in OLD_KEYS}
new_idx = {k: key_index(k) for k in NEW_KEYS}
changed = []

if all(v is None for v in old_idx.values()) and all(v is not None for v in new_idx.values()):
    print("menu: Factory Reset rows already present, Config rows already gone, skipping")
else:
    if any(v is None for v in old_idx.values()):
        _die("update.config subtree is half-present (missing %s), refusing to guess"
             % [k for k, v in old_idx.items() if v is None])
    if any(v is not None for v in new_idx.values()):
        _die("factory-reset rows already present while update.config still exists, refusing to guess")
    # Build the new block from the old lines: only the dotted key prefix
    # changes (plus the parent label), icons and actions stay byte-exact.
    new_lines = []
    for k in OLD_KEYS:
        line = lines[old_idx[k]]
        new_line = re.sub(r'^(\s*)"update\.config((?:\.[a-z]+)?)":',
                          r'\1"setup.config.factory-reset\2":', line, count=1)
        if new_line == line:
            _die('could not rewrite key on line for "%s": %r' % (k, line))
        if k == "update.config":
            new_line = new_line.replace('"label":"Config"', '"label":"Factory Reset"', 1)
            if '"label":"Factory Reset"' not in new_line:
                _die('parent row label is not "Config": %r' % line)
        new_lines.append(new_line)
    new_lines.append(ALL_ROW)
    anchor = key_index("setup.config.themes-list")
    if anchor is None:
        _die('anchor "setup.config.themes-list" not found in menu jsonc')
    for i in sorted(old_idx.values(), reverse=True):
        del lines[i]
    anchor = key_index("setup.config.themes-list")
    lines[anchor + 1:anchor + 1] = new_lines
    changed.append("Factory Reset rows in Setup > Config")
    print("patched: Config subtree moved from Update to Setup > Config as Factory Reset (4 refresh rows + All configs)")

with open(menu, "w") as f:
    f.write("\n".join(lines) + "\n")

# --- validation: the jsonc must still parse exactly like the shell parses
# it (patch 02's check). One bad row empties the whole Super+Alt+Space menu.
with open(menu) as f:
    raw = f.read()
stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', raw, flags=re.M)
stripped = re.sub(r',(\s*[}\]])', r'\1', stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("menu jsonc does not parse, shell would show an empty menu: %s" % e)
for r in ("apps", "appearance", "trigger", "setup", "install", "remove",
          "update", "learn", "system"):
    if r not in parsed:
        _die("menu jsonc missing root entry %s, shell would show an empty menu" % r)


def _row(key):
    row = parsed.get(key)
    if row is None:
        _die("menu jsonc missing row %s" % key)
    return row


# The old subtree must be gone entirely.
for key in OLD_KEYS:
    if parsed.get(key) is not None:
        _die("menu jsonc still has old row %s" % key)
    if raw.count('"%s":' % key) != 0:
        _die('menu key "%s" still occurs in the file' % key)
# The new subtree must be present with the moved actions intact.
parent = _row(NEW_PARENT)
if parent.get("label") != "Factory Reset":
    _die("factory-reset parent label is %r, want 'Factory Reset'" % parent.get("label"))
if parent.get("title") != "Reset to default":
    _die("factory-reset parent title is %r, want 'Reset to default'" % parent.get("title"))
for key, action in EXPECTED_ACTIONS.items():
    row = _row(key)
    if row.get("action") != action:
        _die("moved row %s action changed: %r" % (key, row.get("action")))
all_row = _row(NEW_PARENT + ".all")
if all_row.get("label") != "All configs":
    _die("all-configs row label is %r, want 'All configs'" % all_row.get("label"))
if "hexciri-reinstall-configs" not in all_row.get("action", ""):
    _die("all-configs row does not call hexciri-reinstall-configs")
# Patch 51's rows must be untouched by this move. (The search-provider
# picker rows are gone since patch 175; only the themes-list and sync rows
# remain from patch 51.)
for key in ("setup.config.themes-list",
            "update.themes-sync", "update.icons-sync"):
    if parsed.get(key) is None:
        _die("menu jsonc lost patch 51 row %s" % key)
# No duplicate keys: json.loads keeps the last, so count in the raw text.
for key in NEW_KEYS:
    if raw.count('"%s":' % key) != 1:
        _die('menu key "%s" occurs %d times in the file'
             % (key, raw.count('"%s":' % key)))
print("menu jsonc parses (%d entries, 9 root entries, no update.config rows)"
      % len(parsed))
