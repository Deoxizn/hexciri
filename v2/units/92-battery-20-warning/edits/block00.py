import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/services/battery/BatteryModel.js"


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
    ('function shouldWarnLowBattery(device, dischargingState, threshold, alreadyNotified) {\n'
     '  var level = batteryPercentage(device)\n'
     '  if (level < 0) return { level: level, notify: false, notifiedLowBattery: !!alreadyNotified }\n'
     '\n'
     '  var low = isDischarging(device, dischargingState) && level <= threshold\n'
     '  return {\n'
     '    level: level,\n'
     '    notify: low && !alreadyNotified,\n'
     '    notifiedLowBattery: level <= threshold && !!(alreadyNotified || low)\n'
     '  }\n'
     '}',
     '// Warn once at each threshold the battery falls to while discharging. warnedAt is the lowest\n'
     '// threshold already warned at (0 for none). Charging does not re-arm it, so an AC flap at a\n'
     '// threshold warns once; climbing back above a threshold re-arms that one and those below it.\n'
     'function shouldWarnLowBattery(device, dischargingState, thresholds, warnedAt) {\n'
     '  var warned = Number(warnedAt) || 0\n'
     '  var level = batteryPercentage(device)\n'
     '  if (level < 0) return { level: level, notify: false, warnedAt: warned }\n'
     '\n'
     '  // The lowest threshold the level is at or under, or 0 when above them all.\n'
     '  var reached = 0\n'
     '  for (var i = 0; i < thresholds.length; i++)\n'
     '    if (level <= thresholds[i] && (!reached || thresholds[i] < reached)) reached = thresholds[i]\n'
     '\n'
     '  if (warned && level > warned) warned = reached\n'
     '\n'
     '  var notify = isDischarging(device, dischargingState) && reached > 0 && (!warned || reached < warned)\n'
     '  if (notify) warned = reached\n'
     '  return { level: level, notify: notify, warnedAt: warned }\n'
     '}',
     'BatteryModel: multi-threshold shouldWarnLowBattery'),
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
if 'warnedAt' not in text:
    _die("marker missing after edit: warnedAt")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
