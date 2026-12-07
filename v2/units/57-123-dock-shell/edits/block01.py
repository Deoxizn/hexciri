import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/config/shell.json"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        cfg = json.load(f)
except FileNotFoundError:
    _die("%s not found in fork output" % target)
except ValueError as e:
    _die("%s does not parse: %s" % (target, e))

dock = cfg.get("dock")
if not isinstance(dock, dict):
    _die("config/shell.json has no dock object, live file drifted")
if dock.get("background") == "auto":
    print("config/shell.json already present, skipping")
    sys.exit(0)
if "background" in dock:
    _die("config/shell.json dock already has a background key, live file drifted")
# Insert after position, matching the upstream key order.
new_dock = {}
for k, v in dock.items():
    new_dock[k] = v
    if k == "position":
        new_dock["background"] = "auto"
if "background" not in new_dock:
    new_dock["background"] = "auto"
cfg["dock"] = new_dock
_atomic_write(target, json.dumps(cfg, indent=2) + "\n")
with open(target, encoding="utf-8") as f:
    after = json.load(f)
if after.get("dock", {}).get("background") != "auto":
    _die("config/shell.json dock background is not auto after edit")
# Patch 03 dock pins must survive the rewrite.
pins = ['io.github.lgse.Strata', 'spotify', 'brave-origin', 'dev.zed.Zed', 'kitty']
if after.get("dock", {}).get("pinned") != pins:
    _die("config/shell.json dock pins lost in the rewrite")
# Patch 120 bar background must survive the rewrite.
if after.get("bar", {}).get("background") != "none":
    _die("config/shell.json bar background lost in the rewrite")
print("patched: config/shell.json dock background is auto")
