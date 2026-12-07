import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/services/battery/BatteryModel.js"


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
    ('  return signalsAtStart === signalsNow ? parseActiveProfile(replyText) : current\n}\n\nif (typeof module !== "undefined") {\n  module.exports = {\n    batteryPercentage: batteryPercentage,\n    isDischarging: isDischarging,\n    shouldWarnLowBattery: shouldWarnLowBattery,\n    parseActiveProfile: parseActiveProfile,\n    profileAfterRead: profileAfterRead\n  }\n}',
     '  return signalsAtStart === signalsNow ? parseActiveProfile(replyText) : current\n}\n\n// Re-arm the hardware charge limit after a one-time top-up to 100% once the\n// battery finishes charging or external power is unplugged.\nfunction shouldRearmChargeLimit(topUpOnce, device, onBattery, wasOnBattery, fullyChargedState) {\n  if (!topUpOnce) return false\n  if (wasOnBattery === false && onBattery === true) return true\n  if (onBattery || !device || !device.isPresent) return false\n  return device.state === fullyChargedState || batteryPercentage(device) >= 100\n}\n\nif (typeof module !== "undefined") {\n  module.exports = {\n    batteryPercentage: batteryPercentage,\n    isDischarging: isDischarging,\n    shouldWarnLowBattery: shouldWarnLowBattery,\n    parseActiveProfile: parseActiveProfile,\n    profileAfterRead: profileAfterRead,\n    shouldRearmChargeLimit: shouldRearmChargeLimit\n  }\n}',
     'BatteryModel: shouldRearmChargeLimit'),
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
if 'shouldRearmChargeLimit' not in text:
    _die("marker missing after edit: shouldRearmChargeLimit")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
