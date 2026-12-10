import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/services/BackgroundIntro.qml"

# hunk 1 (5d790126a): import qs.Ui
OLD_0 = r"""import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Keep startup and theme covers alive across background service handoffs.
Item {
"""

NEW_0 = r"""import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Keep startup and theme covers alive across background service handoffs.
Item {
"""

# hunk 2 (5d790126a): color: Commons.Color.background
OLD_1 = r"""        color: Commons.Color.background
      }

      Image {
        id: outgoingFrame
        anchors.fill: parent
        source: root.themeBackground ? Util.fileUrl(root.themeBackground) : ""
        sourceSize: {
          var w = Math.ceil((parent.width || modelData.width) * modelData.devicePixelRatio)
          var h = Math.ceil((parent.height || modelData.height) * modelData.devicePixelRatio)
          var native = root.themeNativeSize
          return native && (native.width < w || native.height < h) ? Qt.size(native.width, native.height) : Qt.size(w, h)
        }
        fillMode: Image.PreserveAspectCrop
        opacity: root.themeOpacity
        // Start decoding while the remaining theme configs render.
        asynchronous: true
        onStatusChanged: panel.coverFrames = 0
        layer.enabled: root.themeCut && root.themeCutProgress > 0
        layer.smooth: true
        layer.effect: MultiEffect {
          maskEnabled: true
          maskInverted: true
          maskSource: cutMask
          maskThresholdMin: 0.5
          maskSpreadAtMin: 0.02
        }
      }
"""

NEW_1 = r"""        color: Commons.Color.background
      }

      // The outgoing wallpaper as it stood: with the bar's mist over it where
      // the bar had one. This window sits above the bar's own mist, so a mist
      // left to that one would drop out for as long as the cover is up.
      Item {
        id: outgoing
        anchors.fill: parent
        opacity: root.themeOpacity
        // Fading, the still and its mist go as one picture: faded each on
        // its own, the mist over them would thin halfway through and thicken
        // again.
        layer.enabled: (root.themeCut && root.themeCutProgress > 0) || (coverMist.visible && root.themeOpacity < 1)
        layer.smooth: true
        layer.effect: root.themeCut ? cutEffect : null

        Component {
          id: cutEffect
          MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: cutMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.02
          }
        }

        Image {
          id: outgoingFrame
          anchors.fill: parent
          source: root.themeBackground ? Util.fileUrl(root.themeBackground) : ""
          sourceSize: {
            var w = Math.ceil((parent.width || modelData.width) * modelData.devicePixelRatio)
            var h = Math.ceil((parent.height || modelData.height) * modelData.devicePixelRatio)
            var native = root.themeNativeSize
            return native && (native.width < w || native.height < h) ? Qt.size(native.width, native.height) : Qt.size(w, h)
          }
          fillMode: Image.PreserveAspectCrop
          // Start decoding while the remaining theme configs render.
          asynchronous: true
          onStatusChanged: panel.coverFrames = 0
        }

        EdgeMist {
          id: coverMist
          readonly property var bar: root.host && root.host.bar && typeof root.host.bar.mistDepthFor === "function" ? root.host.bar : null
          readonly property int depth: bar ? bar.mistDepthFor(panel.screen) : 0
          // Not over the startup cover, which the bar's own mist maps above.
          visible: !!bar && !root.cover && bar.requestedTransparent && !bar.barHidden && bar.mistLevel > 0 && outgoingFrame.status === Image.Ready
          opacity: bar ? bar.mistLevel : 0
          tint: bar ? bar.background : "black"
          edge: bar ? bar.position : "top"
          x: edge === "right" ? parent.width - width : 0
          y: edge === "bottom" ? parent.height - height : 0
          width: vertical ? depth : parent.width
          height: vertical ? parent.height : depth
        }
      }
"""

# hunk 3 (folded from unit 177-shell-restart-no-theme-cover, 2026-12-09,
# Devi: consolidate fix-units into the original unit): the covers panel
# Rectangle paints the solid theme color only on a fresh login
# (startupPending) or a real theme change (themeToken), no flash on a
# plain shell restart. Unit 177 is deleted; the MANIFEST no longer
# lists it. The Rectangle sits above the Image hunk 2 wraps, so in the
# bottom-to-top pairs list this pair goes between hunk 1 and hunk 2.
OLD_2 = r"""      Rectangle {
        anchors.fill: parent
        visible: root.cover
        color: Commons.Color.background
      }
"""

NEW_2 = r"""      Rectangle {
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

pairs = [(OLD_0, NEW_0), (OLD_2, NEW_2), (OLD_1, NEW_1)]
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
    _m = '          id: coverMist'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = "      // The outgoing wallpaper as it stood: with the bar's mist over it where"
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'visible: root.cover && (root.startupPending || root.themeToken !== "")'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: BackgroundIntro.qml cover mist")
else:
    print("shell/services/BackgroundIntro.qml already present, skipping")
