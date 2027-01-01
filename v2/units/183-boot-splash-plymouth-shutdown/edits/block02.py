import json
import os
import re
import sys

# Adds "Refresh boot logo" to the Update menu directly after "Sync Theme Icons"
# (owned here alongside publish_logo, hexciri-theme-set-splash-icon, and the
# dracut sync integration). Runs hexciri-theme-set-splash followed by
# pkexec /usr/share/hexciri/bin/hexciri-boot-sync-dracut inside the floating
# presentation terminal so polkit output and rebuild progress are visible.

FORK_OUT = os.environ.get("FORK_OUT", "")
if not FORK_OUT:
    sys.exit("plymouth-shutdown-edits: FORK_OUT is required")

menu = os.path.join(FORK_OUT, "default/hexciri/hexciri-menu.jsonc")
KEY = "update.boot-logo"
ANCHOR = "update.icons-sync"
ICON_SOURCE = "system.screensaver"
LABEL = "Refresh boot logo"
SEARCH_TERMS = ["splash", "plymouth", "greetd", "screensaver", "dracut"]
ACTION = (
    "hexciri-launch-floating-terminal-with-presentation "
    "'hexciri-theme-set-splash && pkexec /usr/share/hexciri/bin/hexciri-boot-sync-dracut'"
)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(menu, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die(f"{menu} not found in fork output")


def key_index(key):
    hits = [i for i, line in enumerate(lines) if f'"{key}":' in line]
    if len(hits) > 1:
        _die(f'menu key "{key}" occurs {len(hits)} times, refusing to guess')
    return hits[0] if hits else None


def parse(raw_lines):
    raw = "\n".join(raw_lines) + "\n"
    stripped = re.sub(r"^\s*//[^\n]*(\n|$)", "", raw, flags=re.M)
    stripped = re.sub(r",(\s*[}\]])", r"\1", stripped)
    try:
        return json.loads(stripped)
    except Exception as e:
        _die(f"menu jsonc does not parse, shell would show an empty menu: {e}")


parsed = parse(lines)
icon_entry = parsed.get(ICON_SOURCE) or parsed.get(ANCHOR)
if not icon_entry or not icon_entry.get("icon"):
    _die(f"icon source row {ICON_SOURCE} (or {ANCHOR}) has no icon to copy")
icon = icon_entry["icon"]
icon_font = icon_entry.get("iconFont")

row = f'  "{KEY}": {{"icon":{json.dumps(icon, ensure_ascii=False)}'
if icon_font:
    row += ',"iconFont":' + json.dumps(icon_font, ensure_ascii=False)
row += (
    f',"label":{json.dumps(LABEL, ensure_ascii=False)}'
    f',"searchTerms":{json.dumps(SEARCH_TERMS, ensure_ascii=False)}'
    f',"action":{json.dumps(ACTION, ensure_ascii=False)}}},'
)

idx = key_index(KEY)
if idx is not None:
    if lines[idx] == row:
        print(f"menu: {LABEL} already present, skipping")
    elif "hexciri-boot-sync-dracut" in lines[idx]:
        lines[idx] = row
        print(f"patched: {LABEL} row regenerated")
    else:
        _die(f'row "{KEY}" already present with an unexpected value: {lines[idx].strip()}')
else:
    anchor_idx = key_index(ANCHOR)
    if anchor_idx is None:
        _die(f'anchor "{ANCHOR}" not found in menu jsonc')
    lines[anchor_idx + 1:anchor_idx + 1] = [row]
    print(f"patched: {LABEL} row in Update")

tmp = menu + ".tmp183"
with open(tmp, "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")
os.replace(tmp, menu)

# Validate with the same comment/trailing-comma strip as MenuModel.js.
with open(menu, encoding="utf-8") as f:
    raw = f.read()
stripped = re.sub(r"^\s*//[^\n]*(\n|$)", "", raw, flags=re.M)
stripped = re.sub(r",(\s*[}\]])", r"\1", stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:
    _die(f"menu jsonc does not parse after edit: {e}")
for root in ("apps", "appearance", "trigger", "setup", "install", "remove", "update", "learn", "system"):
    if root not in parsed:
        _die(f"menu jsonc missing root entry {root}")
new = parsed.get(KEY)
if not new:
    _die(f"menu jsonc missing new row {KEY}")
if new.get("label") != LABEL:
    _die(f"row label is {new.get('label')!r}, want {LABEL!r}")
if new.get("action") != ACTION:
    _die(f"row action is {new.get('action')!r}, want {ACTION!r}")
if new.get("searchTerms") != SEARCH_TERMS:
    _die(f"row searchTerms is {new.get('searchTerms')!r}, want {SEARCH_TERMS!r}")
if new.get("icon") != icon:
    _die(f"row icon does not match {ICON_SOURCE}")
order = list(parsed)
if order.index(KEY) != order.index(ANCHOR) + 1:
    _die(f"{KEY} is not directly after {ANCHOR} (index {order.index(KEY)} vs {order.index(ANCHOR)})")
key_count = raw.count(f'"{KEY}":')
if key_count != 1:
    _die(f'menu key "{KEY}" occurs {key_count} times')
print(f"menu jsonc parses ({len(parsed)} entries), {KEY} is directly after {ANCHOR}")
