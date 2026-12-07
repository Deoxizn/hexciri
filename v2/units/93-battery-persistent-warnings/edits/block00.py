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
    ('  return { level: level, notify: notify, warnedAt: warned }\n'
     '}\n'
     '\n'
     'function parseActiveProfile(text) {',
     '  return { level: level, notify: notify, warnedAt: warned }\n'
     '}\n'
     '\n'
     'function shouldDismissLowBatteryWarning(device, dischargingState, warningVisible, recoveryThreshold) {\n'
     '  if (!warningVisible || !device || !device.isPresent) return false\n'
     '  return !isDischarging(device, dischargingState) || batteryPercentage(device) > recoveryThreshold\n'
     '}\n'
     '\n'
     'function shouldRearmLowBatteryWarning(device, dischargingState) {\n'
     '  return !!(device && device.isPresent && !isDischarging(device, dischargingState))\n'
     '}\n'
     '\n'
     'function parseActiveProfile(text) {',
     'BatteryModel: shouldDismiss/shouldRearmLowBatteryWarning'),
    ('    profileAfterRead: profileAfterRead,\n'
     '    shouldRearmChargeLimit: shouldRearmChargeLimit\n'
     '  }',
     '    profileAfterRead: profileAfterRead,\n'
     '    shouldRearmChargeLimit: shouldRearmChargeLimit,\n'
     '    shouldDismissLowBatteryWarning: shouldDismissLowBatteryWarning,\n'
     '    shouldRearmLowBatteryWarning: shouldRearmLowBatteryWarning\n'
     '  }',
     'BatteryModel: export dismiss + re-arm helpers'),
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
for marker in ('shouldDismissLowBatteryWarning', 'shouldRearmLowBatteryWarning'):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if 'notifiedLowBattery' in text:
    _die("marker present after edit: notifiedLowBattery (patch 92 state lost)")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
