import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


edit('shell/Ui/KeyboardPanel.qml',
     'import QtQuick\nimport Quickshell\nimport Quickshell.Wayland\nimport qs.Commons\n',
     'import QtQuick\nimport QtQuick.Controls\nimport Quickshell\nimport Quickshell.Wayland\nimport qs.Commons\n',
     'shell/Ui/KeyboardPanel.qml hunk 1')

edit('shell/Ui/KeyboardPanel.qml',
     '  readonly property Item loadedContent: contentLoader.item\n  readonly property real loadedContentHeight: contentLoader.item ? contentLoader.item.implicitHeight : 0\n\n  // Build the content without opening the panel, for callers that need to\n  // reach it first.\n  function ensureContent() {\n',
     "  readonly property Item loadedContent: contentLoader.item\n  readonly property real loadedContentHeight: contentLoader.item ? contentLoader.item.implicitHeight : 0\n\n  // Scrolls `content` as a whole on a screen too short for it. For panels\n  // that don't scroll by themselves.\n  property bool scrollable: false\n  readonly property real availableContentHeight: availableCardHeight > 0 ? availableCardHeight - verticalContentInset : Infinity\n  // The control the keyboard cursor is on, for revealCursor() to bring into view.\n  property Item cursorItem: null\n\n  function revealCursor() {\n    if (!scrollable || !cursorItem) return\n    var top = cursorItem.mapToItem(contentLoader, 0, 0).y - Style.spacing.md\n    var bottom = top + cursorItem.height + Style.spacing.md * 2\n    var y = scroller.contentY\n    if (top < y) y = top\n    else if (bottom > y + scroller.height) y = bottom - scroller.height\n    scroller.contentY = Util.clamp(y, 0, scroller.contentHeight - scroller.height)\n  }\n\n  function scrollToTop() { scroller.contentY = 0 }\n\n  // Build the content without opening the panel, for callers that need to\n  // reach it first.\n  function ensureContent() {\n",
     'shell/Ui/KeyboardPanel.qml hunk 2')

edit('shell/Ui/KeyboardPanel.qml',
     '      // Fades in with the morph, done by the time the card has mostly landed.\n      opacity: Math.min(1, root.morph * 1.6)\n\n      Loader {\n        id: contentLoader\n        anchors.fill: parent\n        focus: true\n        active: !!root.content && (root.open || root.contentRequested)\n        sourceComponent: root.content\n      }\n\n    }\n',
     "      // Fades in with the morph, done by the time the card has mostly landed.\n      opacity: Math.min(1, root.morph * 1.6)\n\n      Flickable {\n        id: scroller\n        anchors.fill: parent\n        contentHeight: root.scrollable ? Math.max(height, root.loadedContentHeight) : height\n        interactive: contentHeight > height\n        clip: interactive\n        boundsBehavior: Flickable.StopAtBounds\n        // In the card's padding, clear of the controls along the edge.\n        ScrollBar.vertical: ScrollBar {\n          parent: contentHolder\n          anchors { top: parent.top; bottom: parent.bottom; left: parent.right }\n          policy: ScrollBar.AsNeeded\n        }\n\n        Loader {\n          id: contentLoader\n          width: scroller.width\n          height: scroller.contentHeight\n          focus: true\n          active: !!root.content && (root.open || root.contentRequested)\n          sourceComponent: root.content\n        }\n      }\n\n    }\n",
     'shell/Ui/KeyboardPanel.qml hunk 3')

edit('shell/plugins/panels/bluetooth/Panel.qml',
     '            visible: !!root.adapter\n            checked: !!root.adapter && root.adapter.enabled\n            hasCursor: root.headerHasCursor\n            foreground: root.bar.foreground\n            anchors.right: parent.right\n            anchors.verticalCenter: parent.verticalCenter\n',
     '            visible: !!root.adapter\n            checked: !!root.adapter && root.adapter.enabled\n            hasCursor: root.headerHasCursor\n            onHasCursorChanged: if (hasCursor) panel.cursorItem = powerSwitch\n            foreground: root.bar.foreground\n            anchors.right: parent.right\n            anchors.verticalCenter: parent.verticalCenter\n',
     'shell/plugins/panels/bluetooth/Panel.qml hunk 4')

print("24166-41: %d edits applied" % changed)
