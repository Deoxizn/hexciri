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


edit('shell/plugins/panels/power/Panel.qml',
     '      showTopUpButton,\n      profiles.length\n    )\n    focusRow = next.focusRow\n    profileIndex = next.profileIndex\n  }\n',
     '      showTopUpButton,\n      profiles.length\n    )\n    // Nothing above the top row takes the cursor, so Up goes on to the readings.\n    if (dy < 0 && next.focusRow === focusRow && next.profileIndex === profileIndex) panel.scrollToTop()\n    else Qt.callLater(panel.revealCursor)\n    focusRow = next.focusRow\n    profileIndex = next.profileIndex\n  }\n',
     'shell/plugins/panels/power/Panel.qml hunk 1')

edit('shell/plugins/panels/power/Panel.qml',
     '    focusTarget: panel.loadedContent\n    contentWidth: panel.fittedContentWidth(Style.space(380))\n    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)\n\n    content: PanelKeyCatcher {\n      id: keyCatcher\n',
     '    focusTarget: panel.loadedContent\n    contentWidth: panel.fittedContentWidth(Style.space(380))\n    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)\n    scrollable: true\n\n    content: PanelKeyCatcher {\n      id: keyCatcher\n',
     'shell/plugins/panels/power/Panel.qml hunk 2')

edit('shell/plugins/panels/power/Panel.qml',
     '      anchors.fill: parent\n      implicitHeight: column.implicitHeight\n      onMoveRequested: function(dx, dy) {\n        if (!root.cursorActive) { root.cursorActive = true; return }\n        root.moveCursor(dx, dy)\n      }\n      onActivateRequested: if (root.cursorActive) root.activateCursor()\n',
     '      anchors.fill: parent\n      implicitHeight: column.implicitHeight\n      onMoveRequested: function(dx, dy) {\n        if (!root.cursorActive) {\n          root.cursorActive = true\n          Qt.callLater(panel.revealCursor)\n          return\n        }\n        root.moveCursor(dx, dy)\n      }\n      onActivateRequested: if (root.cursorActive) root.activateCursor()\n',
     'shell/plugins/panels/power/Panel.qml hunk 3')

edit('shell/plugins/panels/power/Panel.qml',
     '                trackHeight: Math.round(limitLabel.font.pixelSize * 1.2)\n                cursorPad: Style.space(3)\n                hasCursor: root.cursorActive && root.focusRow === "limit"\n                foreground: root.bar.foreground\n                anchors.right: parent.right\n                anchors.verticalCenter: parent.verticalCenter\n',
     '                trackHeight: Math.round(limitLabel.font.pixelSize * 1.2)\n                cursorPad: Style.space(3)\n                hasCursor: root.cursorActive && root.focusRow === "limit"\n                onHasCursorChanged: if (hasCursor) panel.cursorItem = limitSwitch\n                foreground: root.bar.foreground\n                anchors.right: parent.right\n                anchors.verticalCenter: parent.verticalCenter\n',
     'shell/plugins/panels/power/Panel.qml hunk 4')

edit('shell/plugins/panels/power/Panel.qml',
     '                  trackHeight: Math.round(limitLabel.font.pixelSize * 1.2)\n                  cursorPad: Style.space(3)\n                  hasCursor: root.cursorActive && root.focusRow === "topup"\n                  foreground: root.bar.foreground\n                  anchors.right: parent.right\n                  anchors.verticalCenter: parent.verticalCenter\n',
     '                  trackHeight: Math.round(limitLabel.font.pixelSize * 1.2)\n                  cursorPad: Style.space(3)\n                  hasCursor: root.cursorActive && root.focusRow === "topup"\n                  onHasCursorChanged: if (hasCursor) panel.cursorItem = topUpSwitch\n                  foreground: root.bar.foreground\n                  anchors.right: parent.right\n                  anchors.verticalCenter: parent.verticalCenter\n',
     'shell/plugins/panels/power/Panel.qml hunk 5')

edit('shell/plugins/panels/power/Panel.qml',
     '                bordered: true\n                active: root.activeProfile === modelData\n                hasCursor: root.cursorActive && root.focusRow === "profile" && root.profileIndex === index\n                onClicked: root.setProfile(modelData)\n                onHovered: function(h) {\n                  if (h) {\n',
     '                bordered: true\n                active: root.activeProfile === modelData\n                hasCursor: root.cursorActive && root.focusRow === "profile" && root.profileIndex === index\n                onHasCursorChanged: if (hasCursor) panel.cursorItem = profileRow\n                onClicked: root.setProfile(modelData)\n                onHovered: function(h) {\n                  if (h) {\n',
     'shell/plugins/panels/power/Panel.qml hunk 6')

print("24166-186: %d edits applied" % changed)
