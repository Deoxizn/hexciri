import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-hyprland-window-minimize"

# hunk 1 (eb3bc1d86, e7f1cf6b8): # Without a dock there is nowhere to bring a window back from.
OLD_0 = r"""
[[ -n $ADDRESS && $WORKSPACE =~ ^[0-9]+$ ]] || exit 1

# Only floating workspaces have the dock to bring a window back from.
[[ $(hexciri-hyprland-workspace-layout-current "$WORKSPACE") == "floating" ]] || exit 0

remember_minimized_from() {
  local address=$1 workspace=$2 clients tag
"""

NEW_0 = r"""
[[ -n $ADDRESS && $WORKSPACE =~ ^[0-9]+$ ]] || exit 1

# Without a dock there is nowhere to bring a window back from.
[[ $(hexciri-dock visibility) != "off" ]] || exit 0

remember_minimized_from() {
  local address=$1 workspace=$2 clients tag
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

pairs = [(OLD_0, NEW_0)]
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
    _m = '[[ $(hexciri-dock visibility) != "off" ]] || exit 0'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-hyprland-window-minimize visibility-off gate")
else:
    print("bin/hexciri-hyprland-window-minimize already present, skipping")
