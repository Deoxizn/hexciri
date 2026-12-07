import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"

ANSWER_KEYS = {
    "menu.answer.days": {"one": "%1 day", "other": "%1 days"},
    "menu.answer.weeks": {"one": "%1 week", "other": "%1 weeks"},
    "menu.answer.hours": {"one": "%1 hour", "other": "%1 hours"},
    "menu.answer.minutes": "%1 min",
    "menu.answer.hoursAndMinutes": "%1 %2",
    "menu.answer.weeksAndDays": "%1, %2",
    "menu.answer.dateAndSpan": "%1  ·  %2",
    "menu.answer.inDays": "in %1",
    "menu.answer.daysAgo": "%1 ago",
    "menu.answer.today": "Today",
    "menu.answer.nextDay": "%1 (next day)",
    "menu.answer.previousDay": "%1 (day before)",
    "menu.answer.zoneWithAbbr": "%1 (%2)",
    "menu.answer.yourTime": "Your time (%1)",
    "menu.answer.sameTime": "Same time",
    "menu.answer.ahead": "%1 ahead of %2",
    "menu.answer.behind": "%1 behind %2",
    "menu.answer.aheadOfYou": "%1 ahead of you",
    "menu.answer.behindYou": "%1 behind you",
    "menu.answer.hint.any": "Math, units, dates, time zones…",
    "menu.answer.hint.number": "Keep typing the calculation…",
    "menu.answer.hint.unit": "Convert to… (km, lb, °C, cups)",
    "menu.answer.hint.place": "A city, country or time zone…",
    "menu.answer.hint.date": "A date, weekday or holiday…",
    "menu.answer.hint.color": "A hex color like #ff8800…",
    "menu.answer.copyHint": "Tab to copy",
    "menu.answer.bangHint": "Enter to search",
    "menu.answer.copied": "Copied",
}


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".answers-bangs.175.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
    cfg = json.loads(raw)
except FileNotFoundError:
    _die("%s not found in fork output" % target)
except ValueError as e:
    _die("%s does not parse: %s" % (target, e))

if all(k in cfg for k in ANSWER_KEYS):
    print("shell.json menu.answer.* already present, skipping")
    sys.exit(0)
if any(k in cfg for k in ANSWER_KEYS):
    _die("shell.json has some but not all menu.answer.* keys, live file drifted")

# Insert before "menu.inputPrompt" to keep the file alphabetical.
new_cfg = {}
inserted = False
for k, v in cfg.items():
    if k == "menu.inputPrompt" and not inserted:
        for ak, av in ANSWER_KEYS.items():
            new_cfg[ak] = av
        inserted = True
    new_cfg[k] = v
if not inserted:
    _die('shell.json has no "menu.inputPrompt" anchor, live file drifted')
for ak, av in ANSWER_KEYS.items():
    new_cfg.setdefault(ak, av)

text = json.dumps(new_cfg, indent=2, ensure_ascii=False) + "\n"
_atomic_write(target, text)
with open(target, encoding="utf-8") as f:
    after = json.load(f)
for k, v in ANSWER_KEYS.items():
    if after.get(k) != v:
        _die("shell.json key %s is not correct after edit" % k)
print("patched: shell.json menu.answer.* keys (%d)" % len(ANSWER_KEYS))
