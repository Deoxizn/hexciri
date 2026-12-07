import sys

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"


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
    ('  "power.battery": "Battery",',
     '  "power.battery": "Battery",\n  "power.batteryHealth": "Battery health",',
     'i18n: battery-health + charge-limit keys'),
    ('  "power.chargeLimit": "Charge limit",',
     '  "power.chargeLimit": "Charge limit",\n  "power.chargeLimitFailed": "Could not update charge limit",\n  "power.chargeLimitSection": "CHARGE LIMIT",',
     'i18n: battery-health + charge-limit keys'),
    ('  "power.dischargingPhrase9": "Munching reserves",\n  "power.fullyCharged": "Fully charged",\n  "power.holding": "Holding",\n  "power.onBattery": "On battery",\n  "power.powerProfile": "POWER PROFILE",\n  "power.profileBalanced": "Balanced",\n  "power.profilePerformance": "Performance",\n  "power.profilePowerSaver": "Power-saver",\n  "power.threshold": "Threshold",\n  "power.timeLeft": "Time left",\n  "power.timeToFull": "Time to full",\n  "reminders.invalidBody": "Enter the number of minutes",\n  "reminders.invalidTitle": "Invalid reminder",\n  "reminders.messagePrompt": "Reminder message...",',
     '  "power.dischargingPhrase9": "Munching reserves",\n  "power.fullyCharged": "Fully charged",\n  "power.holding": "Holding",\n  "power.holdingAt": "Holding at %1",\n  "power.lastSleep": "Last sleep",\n  "power.onBattery": "On battery",\n  "power.powerProfile": "POWER PROFILE",\n  "power.profileBalanced": "Balanced",\n  "power.profilePerformance": "Performance",\n  "power.profilePowerSaver": "Power-saver",\n  "power.shallowSleep": "Last sleep stayed shallow (S0ix %1)",\n  "power.threshold": "Threshold",\n  "power.timeLeft": "Time left",\n  "power.timeToFull": "Time to full",\n  "power.topUpOnce": "Top up to 100% once",\n  "power.toppingUpNext": "Next charge goes to 100%",\n  "power.toppingUpOnce": "Charging to 100% once",\n  "reminders.invalidBody": "Enter the number of minutes",\n  "reminders.invalidTitle": "Invalid reminder",\n  "reminders.messagePrompt": "Reminder message...",',
     'i18n: holding/last-sleep/shallow-sleep/top-up keys'),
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
if 'power.batteryHealth' not in text:
    _die("marker missing after edit: power.batteryHealth")
if 'power.topUpOnce' not in text:
    _die("marker missing after edit: power.topUpOnce")
if 'power.shallowSleep' not in text:
    _die("marker missing after edit: power.shallowSleep")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
