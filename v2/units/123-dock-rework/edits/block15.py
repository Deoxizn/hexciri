import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Ui/PopupMenuRow.qml"

# hunk 1 (eb3bc1d86, aaf366af0): // menu walked with the keyboard. A row that opens a submenu is marked
OLD_0 = r"""// One row of a small popup menu, like the dock's right-click menu: a label,
// a checkmark when `checked`, and `triggered()` on click. The menu owning it
// closes itself in its handler. `highlighted` lights it as hover does, for a
// menu walked with the keyboard.
Rectangle {
  id: row
"""

NEW_0 = r"""// One row of a small popup menu, like the dock's right-click menu: a label,
// a checkmark when `checked`, and `triggered()` on click. The menu owning it
// closes itself in its handler. `highlighted` lights it as hover does, for a
// menu walked with the keyboard. A row that opens a submenu is marked
// `submenu`; `hovered` lets the menu open it as the pointer arrives.
Rectangle {
  id: row
"""

# hunk 2 (eb3bc1d86, aaf366af0): property string text: ""
OLD_1 = r"""  property string text: ""
  property bool checked: false
  property bool highlighted: false
  signal triggered()

  width: parent ? parent.width : 0
"""

NEW_1 = r"""  property string text: ""
  property bool checked: false
  property bool highlighted: false
  property bool submenu: false
  // The side the submenu opens on, for its mark to point there.
  property bool submenuBefore: Commons.I18n.rightToLeft
  readonly property bool hovered: rowMouse.containsMouse
  // The width the label needs with room kept for a mark after it, for a menu
  // to size itself to its widest row.
  readonly property real contentWidth: label.implicitWidth + Style.spacing.controlPaddingX * 3 + Style.font.body
  signal triggered()

  width: parent ? parent.width : 0
"""

# hunk 3 (eb3bc1d86, aaf366af0): color: rowMouse.containsMouse || highlighted ? Style.hoverFill : "transparent"
OLD_2 = r"""  color: rowMouse.containsMouse || highlighted ? Style.hoverFill : "transparent"

  Text {
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.leftMargin: Style.spacing.controlPaddingX
"""

NEW_2 = r"""  color: rowMouse.containsMouse || highlighted ? Style.hoverFill : "transparent"

  Text {
    id: label
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.leftMargin: Style.spacing.controlPaddingX
"""

# hunk 4 (eb3bc1d86, aaf366af0): }
OLD_3 = r"""  }

  Text {
    visible: row.checked
    anchors.verticalCenter: parent.verticalCenter
    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.controlPaddingX
"""

NEW_3 = r"""  }

  Text {
    visible: row.checked || row.submenu
    anchors.verticalCenter: parent.verticalCenter
    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.controlPaddingX
"""

# hunk 5 (eb3bc1d86, aaf366af0): anchors.right: parent.right
OLD_4 = r"""    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.controlPaddingX
    textFormat: Text.PlainText
    text: "✓"
    color: Commons.Color.accent
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }
"""

NEW_4 = r"""    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.controlPaddingX
    textFormat: Text.PlainText
    text: row.submenu ? (row.submenuBefore ? "‹" : "›") : "✓"
    color: row.submenu ? Commons.Color.popups.text : Commons.Color.accent
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4)]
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
    _m = '  property bool submenu: false'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  readonly property real contentWidth: label.implicitWidth + Style.spacing.controlPaddingX * 3 + Style.font.body'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: PopupMenuRow.qml submenu support")
else:
    print("shell/Ui/PopupMenuRow.qml already present, skipping")
