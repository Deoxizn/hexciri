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
    ('  readonly property int batteryThreshold: 10\n'
     '  property string pendingPowerSource: ""',
     '  // 20 is UPower\'s own PercentageLow, so a pack that cuts out above 10% still gets a warning.\n'
     '  readonly property var batteryThresholds: [20, 10]\n'
     '  property string pendingPowerSource: ""\n'
     '  // A warning that came due while the last one\'s hooks were still running.\n'
     '  property int pendingWarningLevel: -1',
     'battery service: batteryThresholds [20, 10] + pendingWarningLevel'),
    ('    property bool notifiedLowBattery: false\n'
     '  }\n'
     '\n'
     '  WatchedFile {',
     '    property int lowBatteryWarnedAt: 0\n'
     '  }\n'
     '\n'
     '  WatchedFile {',
     'battery service: persisted lowBatteryWarnedAt'),
    ('    var state = BatteryModel.shouldWarnLowBattery(UPower.displayDevice, UPowerDeviceState.Discharging, batteryThreshold, persisted.notifiedLowBattery)\n'
     '    persisted.notifiedLowBattery = state.notifiedLowBattery\n'
     '    if (state.notify) sendLowBatteryWarning(state.level)',
     '    var state = BatteryModel.shouldWarnLowBattery(UPower.displayDevice, UPowerDeviceState.Discharging, batteryThresholds, persisted.lowBatteryWarnedAt)\n'
     '    persisted.lowBatteryWarnedAt = state.warnedAt\n'
     '    if (state.notify) sendLowBatteryWarning(state.level)',
     'battery service: checkBattery uses thresholds + warnedAt'),
    ('    if (warningProcess.running) return\n'
     '    warningProcess.command = [\n'
     '      "hexciri-battery-low",',
     '    if (warningProcess.running) {\n'
     '      pendingWarningLevel = level\n'
     '      return\n'
     '    }\n'
     '    warningProcess.command = [\n'
     '      "hexciri-battery-low",',
     'battery service: queue a warning that comes due while one is running'),
    ('  Process { id: warningProcess }\n'
     '\n'
     '  Process {\n'
     '    id: chargeLimitProcess',
     '  Process {\n'
     '    id: warningProcess\n'
     '    onExited: {\n'
     '      if (root.pendingWarningLevel < 0) return\n'
     '      var level = root.pendingWarningLevel\n'
     '      root.pendingWarningLevel = -1\n'
     '      root.sendLowBatteryWarning(level)\n'
     '    }\n'
     '  }\n'
     '\n'
     '  Process {\n'
     '    id: chargeLimitProcess',
     'battery service: drain the queued warning when the process exits'),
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
if 'notifiedLowBattery' in text:
    _die("marker still present after edit: notifiedLowBattery")
if 'batteryThreshold:' in text:
    _die("marker still present after edit: batteryThreshold:")
for marker in ('batteryThresholds', 'lowBatteryWarnedAt', 'pendingWarningLevel'):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
