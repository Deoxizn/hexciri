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


edit('  // icon, so the open-panel mark takes the painted width instead of the\n  // icon-sized fraction of the slot the fallback assumes.\n  readonly property real openPanelIndicatorWidth: showPercentage && !button.vertical ? button.paintedContentWidth : 0\n  readonly property bool batteryPresent: {\n    var device = UPower.displayDevice\n    return !!(device && device.isPresent)\n  }\n  readonly property bool chargeLimitSupported: root.batteryInfo.limit_supported === "1"\n  readonly property bool chargeLimitEnabled: root.activeChargeLimit === "on" || root.activeChargeLimit === "once"\n  readonly property real chargeLimitFraction: Model.chargeLimitFraction(root.batteryInfo)\n',
     '  // icon, so the open-panel mark takes the painted width instead of the\n  // icon-sized fraction of the slot the fallback assumes.\n  readonly property real openPanelIndicatorWidth: showPercentage && !button.vertical ? button.paintedContentWidth : 0\n  readonly property bool batteryPresent: Model.isMachineBattery(UPower.displayDevice, upowerDeviceTypes())\n  readonly property bool chargeLimitSupported: root.batteryInfo.limit_supported === "1"\n  readonly property bool chargeLimitEnabled: root.activeChargeLimit === "on" || root.activeChargeLimit === "once"\n  readonly property real chargeLimitFraction: Model.chargeLimitFraction(root.batteryInfo)\n',
     'shell/plugins/panels/power/Panel.qml hunk 1')

edit('      Discharging: UPowerDeviceState.Discharging,\n      FullyCharged: UPowerDeviceState.FullyCharged,\n      PendingCharge: UPowerDeviceState.PendingCharge\n    }\n  }\n\n',
     '      Discharging: UPowerDeviceState.Discharging,\n      FullyCharged: UPowerDeviceState.FullyCharged,\n      PendingCharge: UPowerDeviceState.PendingCharge\n    }\n  }\n\n  function upowerDeviceTypes() {\n    return {\n      Battery: UPowerDeviceType.Battery,\n      Unknown: UPowerDeviceType.Unknown\n    }\n  }\n\n',
     'shell/plugins/panels/power/Panel.qml hunk 2')

print("power display devices: %d edits applied" % changed)
