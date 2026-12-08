import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Ui/BackgroundMedia.qml"

# Plain Image decodes one static frame and stops: a GIF wallpaper would
# sit on its first frame forever. AnimatedImage is Image's QMovie-backed
# sibling (same import, same Status enum, same source/sourceSize/fillMode/
# asynchronous/cache API) and plays GIFs automatically (playing defaults
# true, loops infinitely). Only GIFs take the animated path: the movie
# machinery is pointless overhead for the stills that are nearly every
# wallpaper. The base layer is the persistent one (oldFrame/incomingFrame
# in Background.qml are transient, visible only during the 840ms reveal),
# so this is the only file that needs the animated path.
OLD_0 = r"""  Loader {
    id: imageLoader
    anchors.fill: parent
    active: root.path !== "" && !root.video
    sourceComponent: imageComponent
  }

  Component {
    id: imageComponent

    Image {
      readonly property bool ready: status === Image.Ready
      readonly property bool failed: status === Image.Error
      source: !root.constrainDecode || root.decodeSize.width > 0 ? root.imageUrl : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: root.cached
      sourceSize.width: root.constrainDecode ? root.decodeSize.width : (root.version > 0 ? width : 0)
      sourceSize.height: root.constrainDecode ? root.decodeSize.height : (root.version > 0 ? height : 0)
    }
  }
"""

NEW_0 = r"""  // Plain Image decodes one static frame and stops: a GIF wallpaper
  // would sit on its first frame forever. AnimatedImage is Image's
  // QMovie-backed sibling (same import, same Status enum, same
  // source/sourceSize/fillMode/asynchronous/cache API) and plays GIFs
  // automatically (playing defaults true, loops infinitely). Only GIFs
  // take the animated path: the movie machinery is pointless overhead
  // for the stills that are nearly every wallpaper.
  readonly property bool animated: /\.gif$/i.test(root.path)

  Loader {
    id: imageLoader
    anchors.fill: parent
    active: root.path !== "" && !root.video
    sourceComponent: root.animated ? animatedComponent : imageComponent
  }

  Component {
    id: imageComponent

    Image {
      readonly property bool ready: status === Image.Ready
      readonly property bool failed: status === Image.Error
      source: !root.constrainDecode || root.decodeSize.width > 0 ? root.imageUrl : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: root.cached
      sourceSize.width: root.constrainDecode ? root.decodeSize.width : (root.version > 0 ? width : 0)
      sourceSize.height: root.constrainDecode ? root.decodeSize.height : (root.version > 0 ? height : 0)
    }
  }

  Component {
    id: animatedComponent

    AnimatedImage {
      readonly property bool ready: status === AnimatedImage.Ready
      readonly property bool failed: status === AnimatedImage.Error
      source: !root.constrainDecode || root.decodeSize.width > 0 ? root.imageUrl : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      // Every frame of a cached animation is cached: a long or large GIF
      // would hold all of it in memory. A local file loops fine uncached.
      cache: false
      sourceSize.width: root.constrainDecode ? root.decodeSize.width : (root.version > 0 ? width : 0)
      sourceSize.height: root.constrainDecode ? root.decodeSize.height : (root.version > 0 ? height : 0)
    }
  }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".gif-bg.185.", suffix=".tmp")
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
    _m = 'sourceComponent: root.animated ? animatedComponent : imageComponent'
    if out.count(_m) != 1:
        _die(target + ": validation marker occurs %d times after edit, want exactly 1" % out.count(_m))
    _m2 = 'readonly property bool animated: /\\.gif$/i.test(root.path)'
    if out.count(_m2) != 1:
        _die(target + ": validation marker 2 occurs %d times after edit, want exactly 1" % out.count(_m2))
    # The still path must be byte-identical apart from the new component:
    # the Image block itself is untouched.
    _m3 = '    Image {\n      readonly property bool ready: status === Image.Ready'
    if out.count(_m3) != 1:
        _die(target + ": still Image block changed unexpectedly")
    print("patched: shell/Ui/BackgroundMedia.qml GIF AnimatedImage path")
else:
    print("shell/Ui/BackgroundMedia.qml already present, skipping")
