import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Ui/qmldir"

# hunk 1 (5d790126a): EdgeMist 1.0 EdgeMist.qml
OLD_0 = r"""HeroButton 1.0 HeroButton.qml
CursorSurface 1.0 CursorSurface.qml
Dropdown 1.0 Dropdown.qml
FilterInput 1.0 FilterInput.qml
IconContentBounds 1.0 IconContentBounds.qml
KeyboardPanel 1.0 KeyboardPanel.qml
"""

NEW_0 = r"""HeroButton 1.0 HeroButton.qml
CursorSurface 1.0 CursorSurface.qml
Dropdown 1.0 Dropdown.qml
EdgeMist 1.0 EdgeMist.qml
FilterInput 1.0 FilterInput.qml
IconContentBounds 1.0 IconContentBounds.qml
KeyboardPanel 1.0 KeyboardPanel.qml
"""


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
    _m = 'EdgeMist 1.0 EdgeMist.qml'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: qmldir EdgeMist entry")
else:
    print("shell/Ui/qmldir already present, skipping")
