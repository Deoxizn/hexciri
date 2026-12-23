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


edit('shell/plugins/services/battery/Service.qml',
     '  property int powerProfileSignals: 0\n  property int powerProfileReadSignals: 0\n  property int chargeLimitSignals: 0\n  property bool lastOnBattery: UPower.onBattery\n\n  readonly property string stateDir: {\n    var stateHome = Quickshell.env("XDG_STATE_HOME")\n',
     '  property int powerProfileSignals: 0\n  property int powerProfileReadSignals: 0\n  property int chargeLimitSignals: 0\n  property bool lastOnBattery: power.onBattery\n\n  readonly property string stateDir: {\n    var stateHome = Quickshell.env("XDG_STATE_HOME")\n',
     'shell/plugins/services/battery/Service.qml hunk 1')

edit('shell/plugins/services/battery/Service.qml',
     '\n  function recordUsage(save) {\n    if (batteryPercentage() < 0) return\n    var level = Math.round(UPower.displayDevice.percentage * 1000) / 10\n    if (!usageHeld) usage = BatteryModel.parseUsage(usageFile.text())\n\n    var now = { at: Math.floor(Date.now() / 1000), plugged: !UPower.onBattery, screenOn: screenOn, level: level }\n    var persist = BatteryModel.shouldSaveUsage(usageSavedAt, usageSavedLevel, now, save)\n    usage = BatteryModel.recordUsage(usage, usageHeld, now, 90)\n    usageHeld = now\n',
     '\n  function recordUsage(save) {\n    if (batteryPercentage() < 0) return\n    var level = Math.round(power.displayDevice.percentage * 1000) / 10\n    if (!usageHeld) usage = BatteryModel.parseUsage(usageFile.text())\n\n    var now = { at: Math.floor(Date.now() / 1000), plugged: !power.onBattery, screenOn: screenOn, level: level }\n    var persist = BatteryModel.shouldSaveUsage(usageSavedAt, usageSavedLevel, now, save)\n    usage = BatteryModel.recordUsage(usage, usageHeld, now, 90)\n    usageHeld = now\n',
     'shell/plugins/services/battery/Service.qml hunk 2')

edit('shell/plugins/services/battery/Service.qml',
     '  }\n\n  function applyPowerProfile() {\n    pendingPowerSource = UPower.onBattery ? "battery" : "ac"\n    if (!powerProfileProcess.running) runPendingPowerProfile()\n  }\n\n',
     '  }\n\n  function applyPowerProfile() {\n    pendingPowerSource = power.onBattery ? "battery" : "ac"\n    if (!powerProfileProcess.running) runPendingPowerProfile()\n  }\n\n',
     'shell/plugins/services/battery/Service.qml hunk 3')

edit('shell/plugins/services/battery/Service.qml',
     '\n  function checkTopUpOnceRearm() {\n    if (!topUpOnce) return\n    if (BatteryModel.shouldRearmChargeLimit(topUpOnce, UPower.displayDevice, UPower.onBattery, UPower.onBattery, UPowerDeviceState.FullyCharged))\n      rearmChargeLimit()\n  }\n\n',
     '\n  function checkTopUpOnceRearm() {\n    if (!topUpOnce) return\n    if (BatteryModel.shouldRearmChargeLimit(topUpOnce, power.displayDevice, power.onBattery, power.onBattery, UPowerDeviceState.FullyCharged))\n      rearmChargeLimit()\n  }\n\n',
     'shell/plugins/services/battery/Service.qml hunk 4')

edit('shell/plugins/services/battery/Service.qml',
     '    id: topUpRearmDebounce\n    interval: 2000\n    onTriggered: {\n      if (root.topUpOnce && UPower.onBattery) root.rearmChargeLimit()\n    }\n  }\n\n',
     '    id: topUpRearmDebounce\n    interval: 2000\n    onTriggered: {\n      if (root.topUpOnce && power.onBattery) root.rearmChargeLimit()\n    }\n  }\n\n',
     'shell/plugins/services/battery/Service.qml hunk 5')

edit('shell/plugins/services/battery/Service.qml',
     '  }\n\n  Connections {\n    target: UPower\n    function onOnBatteryChanged() {\n      var wasOnBattery = root.lastOnBattery\n      root.lastOnBattery = UPower.onBattery\n      root.recordUsage(true)\n      root.checkBattery()\n      root.applyPowerProfile()\n      root.refreshPowerProfile()\n      if (root.topUpOnce) {\n        if (!wasOnBattery && UPower.onBattery) topUpRearmDebounce.restart()\n        else if (!UPower.onBattery) {\n          topUpRearmDebounce.stop()\n          root.checkTopUpOnceRearm()\n        }\n',
     '  }\n\n  Connections {\n    target: root.power\n    function onOnBatteryChanged() {\n      var wasOnBattery = root.lastOnBattery\n      root.lastOnBattery = power.onBattery\n      root.recordUsage(true)\n      root.checkBattery()\n      root.applyPowerProfile()\n      root.refreshPowerProfile()\n      if (root.topUpOnce) {\n        if (!wasOnBattery && power.onBattery) topUpRearmDebounce.restart()\n        else if (!power.onBattery) {\n          topUpRearmDebounce.stop()\n          root.checkTopUpOnceRearm()\n        }\n',
     'shell/plugins/services/battery/Service.qml hunk 6')

edit('shell/plugins/services/battery/Service.qml',
     '  }\n\n  Connections {\n    target: UPower.displayDevice\n    function onStateChanged() { root.checkTopUpOnceRearm() }\n    function onPercentageChanged() {\n      root.checkTopUpOnceRearm()\n',
     '  }\n\n  Connections {\n    target: root.power.displayDevice\n    function onStateChanged() { root.checkTopUpOnceRearm() }\n    function onPercentageChanged() {\n      root.checkTopUpOnceRearm()\n',
     'shell/plugins/services/battery/Service.qml hunk 7')

print("Group C 186-battery-history-deep-sleep: %d edits applied" % changed)
