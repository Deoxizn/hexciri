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
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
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

bar = cfg.get("bar")
if not isinstance(bar, dict):
    _die("config/shell.json has no bar object, live file drifted")
if bar.get("background") == "none":
    print("config/shell.json already present, skipping")
    sys.exit(0)
if "background" not in bar:
    _die("config/shell.json bar has no background key, live file drifted")
bar["background"] = "none"
_atomic_write(target, json.dumps(cfg, indent=2) + "\n")
with open(target, encoding="utf-8") as f:
    after = json.load(f)
if after.get("bar", {}).get("background") != "none":
    _die("config/shell.json background is not none after edit")
# Patch 03 dock pins must survive the rewrite.
pins = ['io.github.lgse.Strata', 'spotify', 'brave-origin', 'dev.zed.Zed', 'kitty']
if after.get("dock", {}).get("pinned") != pins:
    _die("config/shell.json dock pins lost in the rewrite")
print("patched: config/shell.json bar background is none")
