import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/cli.json"

OLD_SQUARE = """  "window.squareOff": "Disable single-window square aspect ratio",
  "window.squareOn": "Enable single-window square aspect ratio",
"""

NEW_SQUARE = """  "window.squareOff": "Disable single-window square aspect ratio",
  "window.squareOn": "Enable single-window square aspect ratio",
  "window.tiled": "Window tiled",
  "window.tiledHint": "Float it again using Super + T.",
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".cli-json.118.", suffix=".tmp")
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
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if '"window.tiled": "Window tiled",' in raw:
    # NEW_SQUARE contains OLD_SQUARE as its first lines, so whole-block
    # presence cannot tell applied from pristine: check the new keys.
    if raw.count('"window.tiled": "Window tiled",') != 1:
        _die("window.tiled key occurs more than once, live file drifted")
    if raw.count('"window.tiledHint": "Float it again using Super + T.",') != 1:
        _die("window.tiledHint key occurs more than once, live file drifted")
    print("cli.json already present, skipping")
    sys.exit(0)

if OLD_SQUARE not in raw:
    _die("pinned window.square block not found, live file drifted")
if raw.count(OLD_SQUARE) != 1:
    _die("pinned window.square block occurs more than once, want exactly 1")

_atomic_write(target, raw.replace(OLD_SQUARE, NEW_SQUARE, 1))
print("patched: window.tiled keys added to cli.json")
