import sys

root = sys.argv[1]
fp = root + "/shell/plugins/panels/power/Panel.qml"
changed = 0


def edit(old, new, label):
    global changed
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
    print("patched: %s" % label)


# Upstream #23812: the power widget stays available without a battery and
# falls back to the power profile picker; battery-only rows hide.
edit('  readonly property bool batteryPresent: Model.isMachineBattery(UPower.displayDevice, upowerDeviceTypes())\n'
     '  readonly property bool chargeLimitSupported: root.batteryInfo.limit_supported === "1"\n',
     '  readonly property bool batteryPresent: Model.isMachineBattery(UPower.displayDevice, upowerDeviceTypes())\n'
     '  readonly property bool chargeLimitSupported: root.batteryPresent && root.batteryInfo.limit_supported === "1"\n',
     'charge limit requires a present battery')

edit('  function batteryIcon() {\n'
     '    var device = UPower.displayDevice\n'
     '    return Model.batteryIcon(device, root.discharging, upowerStates(), root.chargeRateFresh, root.activeChargeLimit)\n'
     '  }\n',
     '  function batteryIcon() {\n'
     '    var device = UPower.displayDevice\n'
     '    if (!root.batteryPresent) return Model.profileIcon(root.activeProfile)\n'
     '    return Model.batteryIcon(device, root.discharging, upowerStates(), root.chargeRateFresh, root.activeChargeLimit)\n'
     '  }\n',
     'batteryIcon falls back to profile icon without a battery')

edit('  function refresh() {\n'
     '    if (!batteryPresent) return\n\n'
     '    refreshBatteryInfo()\n'
     '    usage = Model.usageChart(batteryService ? batteryService.usage : null, Math.floor(Date.now() / 1000))\n'
     '    if (profiles.length === 0 && !profilesProc.running) profilesProc.running = true\n'
     '  }\n',
     '  function refresh() {\n'
     '    if (batteryPresent) {\n'
     '      refreshBatteryInfo()\n'
     '      usage = Model.usageChart(batteryService ? batteryService.usage : null, Math.floor(Date.now() / 1000))\n'
     '    }\n'
     '    if (profiles.length === 0 && !profilesProc.running) profilesProc.running = true\n'
     '  }\n',
     'refresh reads profiles without a battery')

# Upstream #23902: let the setter decide whether this selection is active.
edit('    actionProc.command = ["hexciri-powerprofiles-set", root.discharging ? "battery" : "ac", profile]\n',
     '    actionProc.command = ["hexciri-powerprofiles-set", "autodetect", profile]\n',
     'power panel applies the selected profile through autodetect')

edit('  onOpenedChanged: {\n'
     '    if (opened) {\n'
     '      if (!batteryPresent) {\n'
     '        // Deferred: closing here writes the very property whose change\n'
     '        // is being notified, which QML reports as a binding loop for\n'
     '        // Panel.opened on every open attempt without a battery.\n'
     '        Qt.callLater(function() { root.close() })\n'
     '        return\n'
     '      }\n\n'
     '      if (batteryService && batteryService.activePowerProfile)\n',
     '  onOpenedChanged: {\n'
     '    if (opened) {\n'
     '      if (batteryService && batteryService.activePowerProfile)\n',
     'panel opens without a battery')

edit('  onBatteryPresentChanged: if (!batteryPresent) close()\n\n'
     '  visible: batteryPresent\n'
     '  implicitWidth: batteryPresent ? button.implicitWidth : 0\n'
     '  implicitHeight: batteryPresent ? button.implicitHeight : 0\n\n'
     '  Connections {\n'
     '    target: PowerProfiles\n'
     '    function onProfileChanged() { root.syncActiveProfile(root.profileName(PowerProfiles.profile)) }\n'
     '  }\n\n'
     '  Connections {\n'
     '    target: root.batteryService\n',
     '  visible: true\n'
     '  implicitWidth: button.implicitWidth\n'
     '  implicitHeight: button.implicitHeight\n\n'
     '  Connections {\n'
     '    target: PowerProfiles\n'
     '    function onProfileChanged() { root.syncActiveProfile(root.profileName(PowerProfiles.profile)) }\n'
     '  }\n\n'
     '  // The service may already hold the profile when this widget gets it, and the\n'
     '  // connections below only hear later changes.\n'
     '  onBatteryServiceChanged: {\n'
     '    if (batteryService && batteryService.activePowerProfile)\n'
     '      syncActiveProfile(batteryService.activePowerProfile)\n'
     '  }\n\n'
     '  Connections {\n'
     '    target: root.batteryService\n',
     'widget stays visible and syncs an existing battery profile')

edit('    labelText: root.showPercentage && !vertical ? Commons.I18n.formatNumber(Math.round(root.batteryFraction * 100)) + "%" : ""\n'
     '    tooltipText: ""\n'
     '    onPressed: function(b) {\n'
     '      if (!root.batteryPresent) return\n'
     '      if (b === Qt.RightButton) root.togglePercentage()\n'
     '      else root.toggle()\n'
     '    }\n',
     '    labelText: root.batteryPresent && root.showPercentage && !vertical ? Commons.I18n.formatNumber(Math.round(root.batteryFraction * 100)) + "%" : ""\n'
     '    tooltipText: ""\n'
     '    onPressed: function(b) {\n'
     '      if (b === Qt.RightButton) {\n'
     '        if (root.batteryPresent) root.togglePercentage()\n'
     '      } else {\n'
     '        root.toggle()\n'
     '      }\n'
     '    }\n',
     'right-click percentage only with a present battery')

edit('    bar: root.bar\n'
     '    open: root.opened && root.batteryPresent\n'
     '    focusTarget: panel.loadedContent\n',
     '    bar: root.bar\n'
     '    open: root.opened\n'
     '    focusTarget: panel.loadedContent\n',
     'panel popup opens without a battery')

edit('            Text {\n'
     '              text: Commons.I18n.t("power.battery")\n'
     '              textFormat: Text.PlainText\n',
     '            Text {\n'
     '              text: root.batteryPresent ? Commons.I18n.t("power.battery") : Commons.I18n.t("power.powerProfile")\n'
     '              textFormat: Text.PlainText\n',
     'hero title falls back to power profile')

edit('              id: heroStatus\n'
     '              textFormat: Text.PlainText\n'
     '              text: root.heroStatusText.toUpperCase()\n',
     '              id: heroStatus\n'
     '              textFormat: Text.PlainText\n'
     '              text: (root.batteryPresent ? root.heroStatusText : Model.profileLabel(root.activeProfile, Commons.I18n.t)).toUpperCase()\n',
     'hero subtitle shows active profile without a battery')

edit('          Text {\n'
     '            id: heroPercent\n'
     '            textFormat: Text.PlainText\n',
     '          Text {\n'
     '            id: heroPercent\n'
     '            visible: root.batteryPresent\n'
     '            textFormat: Text.PlainText\n',
     'hide hero percentage without a battery')

edit('        // ---------- Battery progress bar (+ optional charge limit tick) ----------\n'
     '        Item {\n'
     '          width: parent.width\n'
     '          implicitHeight: Style.space(12)\n',
     '        // ---------- Battery progress bar (+ optional charge limit tick) ----------\n'
     '        Item {\n'
     '          visible: root.batteryPresent\n'
     '          width: parent.width\n'
     '          implicitHeight: Style.space(12)\n',
     'hide battery progress bar without a battery')

edit('        // refuse to flicker the whole panel for that ~1s window.\n'
     '        Row {\n'
     '          visible: root.batteryInfo.percentage !== undefined\n'
     '          width: parent.width\n'
     '          spacing: Style.space(20)\n',
     '        // refuse to flicker the whole panel for that ~1s window.\n'
     '        Row {\n'
     '          visible: root.batteryPresent && root.batteryInfo.percentage !== undefined\n'
     '          width: parent.width\n'
     '          spacing: Style.space(20)\n',
     'hide battery stats without a battery')

edit('        // ---------- Last 24 hours: level, external power, screen-on time ----------\n'
     '        PanelSeparator {\n'
     '          foreground: root.bar.foreground\n'
     '        }\n\n'
     '        Column {\n'
     '          id: usageSection\n'
     '          width: parent.width\n'
     '          spacing: Style.space(10)\n',
     '        // ---------- Last 24 hours: level, external power, screen-on time ----------\n'
     '        PanelSeparator {\n'
     '          visible: root.batteryPresent\n'
     '          foreground: root.bar.foreground\n'
     '        }\n\n'
     '        Column {\n'
     '          id: usageSection\n'
     '          visible: root.batteryPresent\n'
     '          width: parent.width\n'
     '          spacing: Style.space(10)\n',
     'hide battery history without a battery')

print("23812/23902 power panel batteryless: %d edits applied" % changed)
