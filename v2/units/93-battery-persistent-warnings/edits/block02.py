import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/services/battery/Service.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    """Replace old (exactly once) with new; skip if already applied."""
    if new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


REPLACEMENTS = [
    ('  readonly property var batteryThresholds: [20, 10]\n'
     '  property string pendingPowerSource: ""\n'
     "  // A warning that came due while the last one's hooks were still running.\n"
     '  property int pendingWarningLevel: -1',
     '  readonly property var batteryThresholds: [20, 10]\n'
     '  readonly property int lowBatteryWarningRecoveryThreshold: 20\n'
     '  property string pendingPowerSource: ""\n'
     "  // A warning that came due while the last one's hooks were still running.\n"
     '  property int pendingWarningLevel: -1\n'
     '  property bool warningDismissRearmRequested: false',
     'battery service: recovery threshold + dismiss re-arm flag'),
    ('    property int lowBatteryWarnedAt: 0\n'
     '  }',
     '    property int lowBatteryWarnedAt: 0\n'
     '    property bool lowBatteryWarningVisible: false\n'
     '  }',
     'battery service: persisted lowBatteryWarningVisible'),
    ('    var state = BatteryModel.shouldWarnLowBattery(UPower.displayDevice, UPowerDeviceState.Discharging, batteryThresholds, persisted.lowBatteryWarnedAt)\n'
     '    persisted.lowBatteryWarnedAt = state.warnedAt\n'
     '    if (state.notify) sendLowBatteryWarning(state.level)',
     '    var state = BatteryModel.shouldWarnLowBattery(UPower.displayDevice, UPowerDeviceState.Discharging, batteryThresholds, persisted.lowBatteryWarnedAt)\n'
     '    persisted.lowBatteryWarnedAt = state.warnedAt\n'
     '    if (state.notify) sendLowBatteryWarning(state.level)\n'
     '    var shouldDismissWarning = BatteryModel.shouldDismissLowBatteryWarning(UPower.displayDevice, UPowerDeviceState.Discharging, persisted.lowBatteryWarningVisible, lowBatteryWarningRecoveryThreshold)\n'
     '    if (shouldDismissWarning && !warningDismissProcess.running) {\n'
     '      warningDismissRearmRequested = warningDismissRearmRequested || BatteryModel.shouldRearmLowBatteryWarning(UPower.displayDevice, UPowerDeviceState.Discharging)\n'
     '      warningDismissProcess.running = true\n'
     '    }',
     'battery service: dismiss the visible warning on charge/recovery'),
    ('      "hexciri-battery-low",\n'
     '      String(level)\n'
     '    ]\n'
     '    warningProcess.running = true',
     '      "hexciri-battery-low",\n'
     '      String(level)\n'
     '    ]\n'
     '    persisted.lowBatteryWarningVisible = true\n'
     '    warningProcess.running = true',
     'battery service: mark the warning visible when sent'),
    ('      root.sendLowBatteryWarning(level)\n'
     '    }\n'
     '  }\n'
     '\n'
     '  Process {\n'
     '    id: chargeLimitProcess',
     '      root.sendLowBatteryWarning(level)\n'
     '    }\n'
     '  }\n'
     '\n'
     '  Process {\n'
     '    id: warningDismissProcess\n'
     '    command: ["hexciri-battery-low-dismiss"]\n'
     '    onExited: function(exitCode, exitStatus) {\n'
     '      if (exitCode === 0) {\n'
     '        persisted.lowBatteryWarningVisible = false\n'
     '        if (root.warningDismissRearmRequested) {\n'
     '          persisted.lowBatteryWarnedAt = 0\n'
     '          root.warningDismissRearmRequested = false\n'
     '          Qt.callLater(root.checkBattery)\n'
     '        }\n'
     '      }\n'
     '    }\n'
     '  }\n'
     '\n'
     '  Process {\n'
     '    id: chargeLimitProcess',
     'battery service: warning dismiss process'),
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
for marker in ('lowBatteryWarningRecoveryThreshold', 'warningDismissRearmRequested',
               'lowBatteryWarningVisible', 'warningDismissProcess',
               'shouldDismissLowBatteryWarning', 'shouldRearmLowBatteryWarning'):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
for marker in ('batteryThresholds', 'lowBatteryWarnedAt', 'pendingWarningLevel',
               'chargeLimitProcess', 'topUpOnceFile'):
    if marker not in text:
        _die("marker lost after edit (patch 92 / 55 state damaged): %s" % marker)
if 'notifiedLowBattery' in text:
    _die("marker present after edit: notifiedLowBattery (pre-92 state)")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
