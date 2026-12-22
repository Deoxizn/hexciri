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


edit('shell/plugins/panels/network/Panel.qml',
     '    if (selectedIndex < 0 || selectedIndex >= wifiNetworks.length || !canForgetNetwork(wifiNetworks[selectedIndex])) {\n      wifiActionFocused = false\n    }\n  }\n\n  onWifiDeviceChanged: {\n',
     '    if (selectedIndex < 0 || selectedIndex >= wifiNetworks.length || !canForgetNetwork(wifiNetworks[selectedIndex])) {\n      wifiActionFocused = false\n    }\n    if (opened && focusSection === "wifi" && (cursorActive || passwordSsid !== "") && panel.loadedContent)\n      Qt.callLater(panel.loadedContent.revealWifiCursor)\n  }\n\n  onWifiDeviceChanged: {\n',
     'shell/plugins/panels/network/Panel.qml hunk 1')

edit('shell/plugins/panels/network/Panel.qml',
     '    focusTarget: panel.loadedContent\n    contentWidth: panel.fittedContentWidth(Style.space(380))\n    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)\n\n    // Catches all unhandled keys for keyboard navigation. AfterItem priority\n    // lets the passphrase TextField (a child via focus chain) get its keys\n',
     '    focusTarget: panel.loadedContent\n    contentWidth: panel.fittedContentWidth(Style.space(380))\n    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)\n    scrollable: true\n\n    // Catches all unhandled keys for keyboard navigation. AfterItem priority\n    // lets the passphrase TextField (a child via focus chain) get its keys\n',
     'shell/plugins/panels/network/Panel.qml hunk 2')

edit('shell/plugins/panels/network/Panel.qml',
     '      id: keyCatcher\n      property alias heroMeta: heroMeta\n      implicitHeight: column.implicitHeight\n      anchors.fill: parent\n      // Freeze the cursor model while the inline password prompt is open;\n      // the TextField inside owns input until Esc/Enter/Cancel.\n      blocked: root.passwordSsid !== ""\n\n      onMoveRequested: function(dx, dy) {\n        if (!root.cursorActive) {\n          root.cursorActive = true\n          if (dy >= 0) return\n',
     '      id: keyCatcher\n      property alias heroMeta: heroMeta\n      implicitHeight: column.implicitHeight\n      onImplicitHeightChanged: if (root.passwordSsid !== "") Qt.callLater(revealWifiCursor)\n      anchors.fill: parent\n      // Freeze the cursor model while the inline password prompt is open;\n      // the TextField inside owns input until Esc/Enter/Cancel.\n      blocked: root.passwordSsid !== ""\n\n      function revealWifiCursor() {\n        if (networkList.interactive) return\n        const index = root.passwordSsid === "" ? root.selectedIndex : root.wifiIndexForSsid(root.passwordSsid)\n        networkList.forceLayout()\n        const item = networkList.itemAtIndex(index)\n        if (!item) return\n        panel.cursorItem = item\n        panel.revealCursor()\n      }\n\n      onMoveRequested: function(dx, dy) {\n        Qt.callLater(panel.revealCursor)\n        if (!root.cursorActive) {\n          root.cursorActive = true\n          if (dy >= 0) return\n',
     'shell/plugins/panels/network/Panel.qml hunk 3')

edit('shell/plugins/panels/network/Panel.qml',
     '            fontFamily: root.bar.fontFamily\n            fontSize: Style.font.subtitle * 1.5\n            hasCursor: root.qrHeaderHasCursor\n            Layout.alignment: Qt.AlignVCenter\n            onHovered: function(on) { if (on) root.setHeaderCursor(root.qrHeaderIndex) }\n            onClicked: root.summonWifiQr()\n',
     '            fontFamily: root.bar.fontFamily\n            fontSize: Style.font.subtitle * 1.5\n            hasCursor: root.qrHeaderHasCursor\n            onHasCursorChanged: if (hasCursor) panel.cursorItem = qrAction\n            Layout.alignment: Qt.AlignVCenter\n            onHovered: function(on) { if (on) root.setHeaderCursor(root.qrHeaderIndex) }\n            onClicked: root.summonWifiQr()\n',
     'shell/plugins/panels/network/Panel.qml hunk 4')

edit('shell/plugins/panels/network/Panel.qml',
     '            fontFamily: root.bar.fontFamily\n            fontSize: Style.font.subtitle * 1.5\n            hasCursor: root.speedHeaderHasCursor\n            Layout.alignment: Qt.AlignVCenter\n            onHovered: function(on) { if (on) root.setHeaderCursor(root.speedHeaderIndex) }\n            onClicked: root.summonSpeedTest()\n',
     '            fontFamily: root.bar.fontFamily\n            fontSize: Style.font.subtitle * 1.5\n            hasCursor: root.speedHeaderHasCursor\n            onHasCursorChanged: if (hasCursor) panel.cursorItem = speedAction\n            Layout.alignment: Qt.AlignVCenter\n            onHovered: function(on) { if (on) root.setHeaderCursor(root.speedHeaderIndex) }\n            onClicked: root.summonSpeedTest()\n',
     'shell/plugins/panels/network/Panel.qml hunk 5')

edit('shell/plugins/panels/network/Panel.qml',
     '            visible: root.canToggleWifi\n            checked: Networking.wifiEnabled\n            hasCursor: root.toggleHeaderHasCursor\n            foreground: root.bar.foreground\n            Layout.alignment: Qt.AlignVCenter\n            onHovered: function(on) { if (on) root.setHeaderCursor(root.toggleHeaderIndex) }\n',
     '            visible: root.canToggleWifi\n            checked: Networking.wifiEnabled\n            hasCursor: root.toggleHeaderHasCursor\n            onHasCursorChanged: if (hasCursor) panel.cursorItem = powerSwitch\n            foreground: root.bar.foreground\n            Layout.alignment: Qt.AlignVCenter\n            onHovered: function(on) { if (on) root.setHeaderCursor(root.toggleHeaderIndex) }\n',
     'shell/plugins/panels/network/Panel.qml hunk 6')

edit('shell/plugins/panels/network/Panel.qml',
     '        bordered: true\n        active: true\n        hasCursor: root.cursorActive && root.focusSection === "portal"\n        onHovered: function(on) {\n          if (!on) return\n          root.cursorActive = true\n',
     '        bordered: true\n        active: true\n        hasCursor: root.cursorActive && root.focusSection === "portal"\n        onHasCursorChanged: if (hasCursor) panel.cursorItem = portalAction\n        onHovered: function(on) {\n          if (!on) return\n          root.cursorActive = true\n',
     'shell/plugins/panels/network/Panel.qml hunk 7')

edit('shell/plugins/panels/network/Panel.qml',
     '              checked: !root.bandPinned\n              busy: root.bandBusy\n              hasCursor: root.cursorActive && root.focusSection === "band" && root.bandAutoFocused\n              foreground: root.bar.foreground\n              onToggled: root.toggleBandAuto()\n\n',
     '              checked: !root.bandPinned\n              busy: root.bandBusy\n              hasCursor: root.cursorActive && root.focusSection === "band" && root.bandAutoFocused\n              onHasCursorChanged: if (hasCursor) panel.cursorItem = bandAutoSwitch\n              foreground: root.bar.foreground\n              onToggled: root.toggleBandAuto()\n\n',
     'shell/plugins/panels/network/Panel.qml hunk 8')

edit('shell/plugins/panels/network/Panel.qml',
     '    selected: root.bandEffective === band\n    hasCursor: root.cursorActive && root.focusSection === "band"\n      && !root.bandAutoFocused && root.bandIndex === slot\n\n    onClicked: root.setBand(band)\n\n',
     '    selected: root.bandEffective === band\n    hasCursor: root.cursorActive && root.focusSection === "band"\n      && !root.bandAutoFocused && root.bandIndex === slot\n    onHasCursorChanged: if (hasCursor) panel.cursorItem = pill\n\n    onClicked: root.setBand(band)\n\n',
     'shell/plugins/panels/network/Panel.qml hunk 9')

edit('shell/plugins/panels/network/Panel.qml',
     '    // up `hasCursor`.\n    active: root.dnsEffective === provider\n    hasCursor: root.cursorActive && root.focusSection === "dns" && root.dnsIndex === index\n\n    onHovered: function(isHovered) {\n      if (!isHovered) return\n',
     '    // up `hasCursor`.\n    active: root.dnsEffective === provider\n    hasCursor: root.cursorActive && root.focusSection === "dns" && root.dnsIndex === index\n    onHasCursorChanged: if (hasCursor) panel.cursorItem = pill\n\n    onHovered: function(isHovered) {\n      if (!isHovered) return\n',
     'shell/plugins/panels/network/Panel.qml hunk 10')

edit('shell/plugins/panels/network/Panel.qml',
     '    readonly property bool forgetVisible: canForget && (!requiresCredentials || forgetFocused || rightMouse.containsMouse)\n\n    hasCursor: root.cursorActive && isSelected && !root.wifiActionFocused\n    current: isConnected\n    foreground: root.bar.foreground\n    fill: root.hoverFill\n',
     '    readonly property bool forgetVisible: canForget && (!requiresCredentials || forgetFocused || rightMouse.containsMouse)\n\n    hasCursor: root.cursorActive && isSelected && !root.wifiActionFocused\n    onIsSelectedChanged: if (isSelected) panel.cursorItem = row\n    current: isConnected\n    foreground: root.bar.foreground\n    fill: root.hoverFill\n',
     'shell/plugins/panels/network/Panel.qml hunk 11')

print("24166-87: %d edits applied" % changed)
