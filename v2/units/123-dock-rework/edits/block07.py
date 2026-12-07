import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/menu.json"

# hunk 1 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "appearance.dock": {
OLD_0 = r"""  "appearance.dock": {
    "label": "Dock"
  },
  "appearance.dock.autohide": {
    "label": "Auto-hide Dock"
  },
  "appearance.dock.always-on": {
    "label": "Always-on Dock"
  },
  "appearance.dock.position": {
    "label": "Dock Position"
  },
  "appearance.dock.position.top": {
    "label": "Top Dock"
"""

NEW_0 = r"""  "appearance.dock": {
    "label": "Dock"
  },
  "appearance.dock.position": {
    "label": "Dock Position"
  },
  "appearance.dock.visibility": {
    "label": "Dock Visibility"
  },
  "appearance.dock.visibility.always": {
    "label": "Show Dock"
  },
  "appearance.dock.visibility.first-app": {
    "label": "Hide Dock on App"
  },
  "appearance.dock.visibility.hidden": {
    "label": "Hide Dock"
  },
  "appearance.dock.visibility.off": {
    "label": "Disable Dock"
  },
  "appearance.dock.background": {
    "label": "Dock Background"
  },
  "appearance.dock.background.auto": {
    "label": "Auto Dock"
  },
  "appearance.dock.background.clear": {
    "label": "Clear Dock"
  },
  "appearance.dock.background.glassy": {
    "label": "Glassy Dock"
  },
  "appearance.dock.position.top": {
    "label": "Top Dock"
"""

# hunk 2 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "update.config.shell": {
OLD_1 = r"""  "update.config.shell": {
    "label": "Shell"
  },
  "update.hardware.audio": {
    "label": "Audio"
  },
"""

NEW_1 = r"""  "update.config.shell": {
    "label": "Shell"
  },
  "setup.config.factory-reset.dock": {
    "label": "Dock"
  },
  "update.hardware.audio": {
    "label": "Audio"
  },
"""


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
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '"appearance.dock.background.auto": {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '"setup.config.factory-reset.dock": {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: menu.json dock keys")
else:
    print("default/i18n/en/menu.json already present, skipping")
