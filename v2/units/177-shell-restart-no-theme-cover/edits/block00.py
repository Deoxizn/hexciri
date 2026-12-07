import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/services/BackgroundIntro.qml"

# The covers panel Rectangle: solid theme background color behind the
# outgoing wallpaper image. On a plain shell restart it is a bright
# fullscreen flash while the image decodes; the live desktop already
# shows the same wallpaper underneath, so the color buys nothing there.
# Keep it for a fresh login (startupPending) and for a real theme or
# background change (themeToken set by prepareTheme); hide it otherwise.
OLD = """      Rectangle {
        anchors.fill: parent
        visible: root.cover
        color: Commons.Color.background
      }
"""

NEW = """      Rectangle {
        anchors.fill: parent
        visible: root.cover && (root.startupPending || root.themeToken !== "")
        color: Commons.Color.background
      }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".no-theme-cover.177.", suffix=".tmp")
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

if NEW in raw:
    if raw.count(NEW) != 1:
        _die("%s: new block occurs %d times, want exactly 1" % (target, raw.count(NEW)))
    print("shell/services/BackgroundIntro.qml already present, skipping")
    sys.exit(0)
if raw.count(OLD) != 1:
    _die("%s: anchor occurs %d times, want exactly 1" % (target, raw.count(OLD)))
out = raw.replace(OLD, NEW, 1)
_atomic_write(target, out)
_m = 'visible: root.cover && (root.startupPending || root.themeToken !== "")'
if out.count(_m) != 1:
    _die(target + ": validation marker occurs %d times after edit, want exactly 1" % out.count(_m))
print("patched: BackgroundIntro.qml no theme-color flash on plain shell restart")
