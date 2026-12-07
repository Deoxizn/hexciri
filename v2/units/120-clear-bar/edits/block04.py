import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Ui/WidgetButton.qml"

# hunk 1 (5d790126a): ? 0
OLD_0 = r"""      ? 0
      : (labelMetrics.descent - labelMetrics.ascent + labelMetrics.tightBoundingRect("0").height) / 2
    text: root.text
    color: root.active && root.useActiveColor ? root.activeColor : root.foreground
    font.family: root.fontFamily
    font.pixelSize: root.fontSize
    renderType: Text.NativeRendering
"""

NEW_0 = r"""      ? 0
      : (labelMetrics.descent - labelMetrics.ascent + labelMetrics.tightBoundingRect("0").height) / 2
    text: root.text
    // Only the label's own turn to and from its active color is faded here.
    // The bar fades its foreground itself, and a second fade on top of that
    // one chases it, leaving the clock and workspace numbers trailing behind
    // the icons, which take the bar's color as it comes.
    property real activeBlend: root.active && root.useActiveColor ? 1 : 0
    color: Util.mix(root.foreground, root.activeColor, activeBlend)
    font.family: root.fontFamily
    font.pixelSize: root.fontSize
    renderType: Text.NativeRendering
"""

# hunk 2 (5d790126a): horizontalAlignment: Text.AlignHCenter
OLD_1 = r"""    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    Behavior on color {
      enabled: !root.bar || root.bar.foregroundAnimationEnabled
      ColorAnimation { duration: Style.duration(160) }
    }
  }
"""

NEW_1 = r"""    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    Behavior on activeBlend {
      enabled: !root.bar || root.bar.foregroundAnimationEnabled
      NumberAnimation { duration: Style.duration(160) }
    }
  }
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
    _m = '    property real activeBlend: root.active && root.useActiveColor ? 1 : 0'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: WidgetButton.qml activeBlend fade")
else:
    print("shell/Ui/WidgetButton.qml already present, skipping")
