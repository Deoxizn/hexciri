import json
import re
import sys

fork = sys.argv[1]
menu = fork + "/default/hexciri/hexciri-menu.jsonc"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


TARGET_KEY = "setup.security.fingerprint"
OLD_ACTION = "hexciri-launch-floating-terminal-with-presentation hexciri-setup-security-fingerprint"
NEW_ACTION = "hexciri-setup-security-fingerprint"

try:
    with open(menu) as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output" % menu)


def key_index(key):
    hits = [i for i, l in enumerate(lines) if ('"%s":' % key) in l]
    if len(hits) > 1:
        _die('menu key "%s" occurs %d times, refusing to guess' % (key, len(hits)))
    return hits[0] if hits else None


tgt = key_index(TARGET_KEY)
if tgt is None:
    _die('target row "setup.security.fingerprint" not found in menu jsonc')
tgt_line = lines[tgt]
if '"label":"Fingerprint"' not in tgt_line:
    _die('target row is not the Fingerprint row: %r' % tgt_line)
if '"when":"hexciri-hw-fingerprint"' not in tgt_line:
    _die('target row when-guard changed: %r' % tgt_line)
if NEW_ACTION in tgt_line and OLD_ACTION not in tgt_line:
    print("menu: Fingerprint row already calls the setup directly, skipping")
elif OLD_ACTION not in tgt_line:
    _die('target row action changed: %r' % tgt_line)
else:
    lines[tgt] = tgt_line.replace(OLD_ACTION, NEW_ACTION, 1)
    with open(menu, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("patched: Fingerprint menu row calls hexciri-setup-security-fingerprint directly")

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
row = parsed.get(TARGET_KEY)
if row is None:
    _die("menu jsonc missing row %s" % TARGET_KEY)
if row.get("label") != "Fingerprint":
    _die("fingerprint row label is %r, want 'Fingerprint'" % row.get("label"))
if row.get("action") != NEW_ACTION:
    _die("fingerprint row action is %r, want %r" % (row.get("action"), NEW_ACTION))
if raw.count('"%s":' % TARGET_KEY) != 1:
    _die('menu key "%s" occurs %d times in the file'
         % (TARGET_KEY, raw.count('"%s":' % TARGET_KEY)))
print("menu jsonc parses (%d entries, 9 root entries, setup.security.fingerprint action %s)"
      % (len(parsed), NEW_ACTION))
