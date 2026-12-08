import json
import re
import sys

root = sys.argv[1]
menu = root + "/default/hexciri/hexciri-menu.jsonc"
with open(menu, encoding="utf-8") as f:
    text = f.read()
lines = text.splitlines()

def key_of(line):
    m = re.match(r'\s*"([^"]+)"\s*:', line)
    return m.group(1) if m else None

keys = [key_of(l) for l in lines]
if "system.screensaver" in keys:
    sys.exit("system.screensaver appeared between the bash check and this edit")
if "system.about" not in keys:
    sys.exit("menu anchor missing: system.about")
if "system.lock" not in keys:
    sys.exit("menu anchor missing: system.lock")
about_i = keys.index("system.about")
lock_i = keys.index("system.lock")
if lock_i != about_i + 1:
    sys.exit("menu anchors not adjacent: system.about at %d, system.lock at %d" % (about_i, lock_i))

icon = None
for line in lines:
    if key_of(line) == "trigger.toggle.screensaver-on":
        m = re.search(r'"icon"\s*:\s*"([^"]+)"', line)
        icon = m.group(1) if m else None
        break
if not icon:
    sys.exit("menu icon source missing: trigger.toggle.screensaver-on has no icon to copy")

row = '  "system.screensaver": {"icon":"%s","label":"Screensaver","action":"hexciri-launch-screensaver force"},' % icon
lines.insert(lock_i, row)
new_text = "\n".join(lines) + "\n"

# JSONC validation: strip full-line // comments and the file's one
# trailing comma (last entry before the closing brace -- valid JSONC,
# invalid strict JSON), then parse. This validates only; the file
# written above keeps its original bytes otherwise.
body = [l for l in new_text.splitlines() if not l.strip().startswith("//")]
for i in range(len(body) - 1, -1, -1):
    if body[i].strip() == "}":
        j = i - 1
        while j >= 0 and body[j].strip() == "":
            j -= 1
        if j >= 0 and body[j].rstrip().endswith(","):
            body[j] = body[j].rstrip()[:-1]
        break
try:
    json.loads("\n".join(body))
except ValueError as e:
    sys.exit("menu jsonc does not parse after the edit: %s" % e)

with open(menu, "w", encoding="utf-8") as f:
    f.write(new_text)
print("menu: restored system.screensaver (icon copied from trigger.toggle.screensaver-on)")
