import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/services/battery/Service.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    """Replace old (exactly once) with new; skip if already applied."""
    if new == "":
        if old not in text:
            print("%s: already present, skipping" % label)
            return text, 0
    elif new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


REPLACEMENTS = [
    ('  property bool powerProfileReadPending: false\n  property int powerProfileSignals: 0\n  property int powerProfileReadSignals: 0\n\n  PersistentProperties {\n    id: persisted',
     '  property bool powerProfileReadPending: false\n  property int powerProfileSignals: 0\n  property int powerProfileReadSignals: 0\n  property int chargeLimitSignals: 0\n  property bool lastOnBattery: UPower.onBattery\n\n  readonly property string topUpOncePath: {\n    var stateHome = Quickshell.env("XDG_STATE_HOME")\n    if (!stateHome) stateHome = Quickshell.env("HOME") + "/.local/state"\n    return stateHome + "/hexciri/battery/top-up-once"\n  }\n  readonly property bool topUpOnce: topUpOnceFile.text.trim().length > 0\n  onTopUpOnceChanged: if (topUpOnce) checkTopUpOnceRearm()\n\n  PersistentProperties {\n    id: persisted',
     'battery service: charge-limit state + top-up-once file'),
    ('    property bool notifiedLowBattery: false\n  }\n\n  function batteryPercentage() {\n    return BatteryModel.batteryPercentage(UPower.displayDevice)\n  }',
     '    property bool notifiedLowBattery: false\n  }\n\n  WatchedFile {\n    id: topUpOnceFile\n    path: root.topUpOncePath\n  }\n\n  function batteryPercentage() {\n    return BatteryModel.batteryPercentage(UPower.displayDevice)\n  }',
     'battery service: watch top-up-once marker'),
    ('    powerProfileReadProcess.running = true\n  }\n\n  function profileName(profile) {\n    switch (profile) {\n      case PowerProfile.PowerSaver: return "power-saver"',
     '    powerProfileReadProcess.running = true\n  }\n\n  function refreshChargeLimit() {\n    topUpOnceFile.reread()\n    chargeLimitSignals++\n    checkTopUpOnceRearm()\n  }\n\n  function rearmChargeLimit() {\n    if (chargeLimitProcess.running) return\n    chargeLimitProcess.command = ["hexciri-battery-limit", "on"]\n    chargeLimitProcess.running = true\n  }\n\n  function checkTopUpOnceRearm() {\n    if (!topUpOnce) return\n    if (BatteryModel.shouldRearmChargeLimit(topUpOnce, UPower.displayDevice, UPower.onBattery, UPower.onBattery, UPowerDeviceState.FullyCharged))\n      rearmChargeLimit()\n  }\n\n  function profileName(profile) {\n    switch (profile) {\n      case PowerProfile.PowerSaver: return "power-saver"',
     'battery service: refresh/rearm/checkTopUpOnceRearm'),
    ('\n  Process { id: warningProcess }\n\n  Process {\n    id: powerProfileProcess\n    onExited: {',
     "\n  Process { id: warningProcess }\n\n  Process {\n    id: chargeLimitProcess\n    onExited: root.refreshChargeLimit()\n  }\n\n  // Wait briefly on unplug before re-arming a one-time top-up so USB-C PD\n  // power-role renegotiation glitches don't cancel a charge early.\n  Timer {\n    id: topUpRearmDebounce\n    interval: 2000\n    onTriggered: {\n      if (root.topUpOnce && UPower.onBattery) root.rearmChargeLimit()\n    }\n  }\n\n  Process {\n    id: powerProfileProcess\n    onExited: {",
     'battery service: charge-limit process + rearm debounce'),
    ('    target: "battery"\n\n    function refreshPowerProfile(): void { root.refreshPowerProfile() }\n  }\n\n  Timer {',
     '    target: "battery"\n\n    function refreshPowerProfile(): void { root.refreshPowerProfile() }\n    function refreshChargeLimit(): void { root.refreshChargeLimit() }\n  }\n\n  Timer {',
     'battery service: IPC refreshChargeLimit'),
    ('  Connections {\n    target: UPower\n    function onOnBatteryChanged() {\n      root.checkBattery()\n      root.applyPowerProfile()\n      root.refreshPowerProfile()\n    }\n  }\n\n  Component.onCompleted: root.refreshPowerProfile()\n}',
     '  Connections {\n    target: UPower\n    function onOnBatteryChanged() {\n      var wasOnBattery = root.lastOnBattery\n      root.lastOnBattery = UPower.onBattery\n      root.checkBattery()\n      root.applyPowerProfile()\n      root.refreshPowerProfile()\n      if (root.topUpOnce) {\n        if (!wasOnBattery && UPower.onBattery) topUpRearmDebounce.restart()\n        else if (!UPower.onBattery) {\n          topUpRearmDebounce.stop()\n          root.checkTopUpOnceRearm()\n        }\n      }\n    }\n  }\n\n  Connections {\n    target: UPower.displayDevice\n    function onStateChanged() { root.checkTopUpOnceRearm() }\n    function onPercentageChanged() { root.checkTopUpOnceRearm() }\n  }\n\n  Component.onCompleted: {\n    root.refreshPowerProfile()\n    root.checkTopUpOnceRearm()\n  }\n}',
     'battery service: rearm on unplug/state change'),
]

try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

applied = 0
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
if 'topUpOnceFile' not in text:
    _die("marker missing after edit: topUpOnceFile")
if 'refreshChargeLimit' not in text:
    _die("marker missing after edit: refreshChargeLimit")
if 'chargeLimitProcess' not in text:
    _die("marker missing after edit: chargeLimitProcess")
if 'topUpRearmDebounce' not in text:
    _die("marker missing after edit: topUpRearmDebounce")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
