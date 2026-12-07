import sys

fork = sys.argv[1]
target = fork + "/bin/hexciri-battery-low"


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
    ('hexciri-notification-send -g',
     'hexciri-notification-send --transient -g',
     'battery-low: --transient'),
    ('-u normal "$(hexciri-i18n battery.lowTitle)"',
     '-u critical "$(hexciri-i18n battery.lowTitle)"',
     'battery-low: critical urgency'),
    (' -i battery-caution -t 30000\nhexciri-hook battery-low "$level"',
     ' -i battery-caution\nhexciri-hook battery-low "$level"',
     'battery-low: drop the misleading 30 s expiry'),
]

try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if "omarchy-notification-send" in text or "omarchy-i18n" in text or "omarchy-hook" in text:
    _die("bin/hexciri-battery-low still carries unrenamed omarchy- calls (rename step did not run?)")

applied = 0
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
if "-t 30000" in text:
    _die("marker still present after edit: -t 30000")
if "--transient" not in text or "-u critical" not in text:
    _die("marker missing after edit: --transient / -u critical")
if 'hexciri-hook battery-low' not in text:
    _die("marker missing after edit: hexciri-hook battery-low")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
