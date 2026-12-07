import json
import sys

fork = sys.argv[1]
target = fork + "/default/chromium/policies/hexciri-low-memory.json"

NEW_FILE = '{\n  "HighEfficiencyModeEnabled": true,\n  "MemorySaverModeSavings": 1\n}\n'


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target) as f:
        existing = f.read()
    if existing == NEW_FILE:
        print("default/chromium/policies/hexciri-low-memory.json already present, skipping")
    else:
        _die("hexciri-low-memory.json already exists with different content, refusing to overwrite")
except FileNotFoundError:
    with open(target, "w") as f:
        f.write(NEW_FILE)
    print("patched: default/chromium/policies/hexciri-low-memory.json staged")

with open(target) as f:
    raw = f.read()
try:
    parsed = json.loads(raw)
except ValueError as e:
    _die("hexciri-low-memory.json is not valid JSON: %s" % e)
if parsed != {"HighEfficiencyModeEnabled": True, "MemorySaverModeSavings": 1}:
    _die("hexciri-low-memory.json content is %r, want HighEfficiencyModeEnabled + MemorySaverModeSavings 1" % parsed)
print("hexciri-low-memory.json verified (valid JSON, Balanced Memory Saver)")
