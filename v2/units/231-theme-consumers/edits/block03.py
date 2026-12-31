import json
import os
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("ERROR: %s not in fork output, cannot apply %s" % (path, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old in s:
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s.replace(old, new, 1))
        changed += 1
        print("patched: %s" % label)
        return
    if new in s:
        print("%s: already present, skipping" % label)
        return
    print("ERROR: anchor not found in %s: %s" % (fp, label), file=sys.stderr)
    sys.exit(1)


# --- ActiveWindow.qml: min width + tooltip on title (25194) ---
edit(
    "shell/plugins/bar/widgets/ActiveWindow.qml",
    '  readonly property int maxLabelWidth: Number(setting("maxWidth", 280))\n'
    '\n'
    '  visible: title !== "" && !vertical\n'
    '  implicitWidth: visible ? Math.min(maxLabelWidth, labelText.implicitWidth) + Style.spacing.controlPaddingX * 2 : 0\n',
    '  readonly property int maxLabelWidth: Number(setting("maxWidth", 280))\n'
    '  // Holds this much room whatever the title, so what stands beside it keeps still.\n'
    '  readonly property int minLabelWidth: Number(setting("minWidth", 0))\n'
    '  readonly property bool tooltipHovered: visible && opacity > 0 && mouseArea.containsMouse\n'
    '\n'
    '  visible: (title !== "" || minLabelWidth > 0) && !vertical\n'
    '  implicitWidth: visible ? Math.max(minLabelWidth, Math.min(maxLabelWidth, labelText.implicitWidth)) + Style.spacing.controlPaddingX * 2 : 0\n',
    "ActiveWindow.qml minWidth + tooltipHovered",
)

edit(
    "shell/plugins/bar/widgets/ActiveWindow.qml",
    '  MouseArea {\n'
    '    anchors.fill: parent\n'
    '    hoverEnabled: true\n'
    '    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton\n',
    '  MouseArea {\n'
    '    id: mouseArea\n'
    '    anchors.fill: parent\n'
    '    hoverEnabled: true\n'
    '    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton\n',
    "ActiveWindow.qml mouseArea id",
)

edit(
    "shell/plugins/bar/widgets/ActiveWindow.qml",
    '    onEntered: if (root.bar) root.bar.showTooltip(root, root.title)\n',
    '    onEntered: if (root.bar && root.title) root.bar.showTooltip(root, root.title)\n',
    "ActiveWindow.qml tooltip only with a title",
)

# --- en i18n keys for desktop-icons (fork lacked the upstream base keys) ---
fp = os.path.join(root, "default/i18n/en/shell.json")
with open(fp, encoding="utf-8") as f:
    i18n = f.read()
needle = '  "diskSpeedtest.failed": "Disk speed test failed",\n'
keys = (
    '  "desktopIcons.browser": "Browser",\n'
    '  "desktopIcons.computer": "Computer",\n'
    '  "desktopIcons.disk": "Hard Disk",\n'
    '  "desktopIcons.documents": "Documents",\n'
    '  "desktopIcons.home": "Home",\n'
    '  "desktopIcons.network": "Network",\n'
    '  "desktopIcons.settings": "Settings",\n'
    '  "desktopIcons.terminal": "Terminal",\n'
    '  "desktopIcons.trash": "Trash",\n'
)
if '"desktopIcons.home"' in i18n:
    print("default/i18n/en/shell.json desktopIcons keys already present, skipping")
elif needle not in i18n:
    print("ERROR: i18n anchor missing", file=sys.stderr)
    sys.exit(1)
else:
    i18n = i18n.replace(needle, keys + needle, 1)
    json.loads(i18n)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(i18n)
    changed += 1
    print("patched: desktopIcons i18n keys")

print("theme layout and desktop icons: %d edits applied" % changed)
