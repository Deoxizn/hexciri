import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"

# Upstream PR #22209 (0b21a490f): Deep sleep + Stand-by labels, day-scale
# duration formats; Last sleep label goes away with the panel row.
# durationDays/durationDaysHours sit AFTER durationMinutes (upstream:
# alphabetical, before durationHours) so unit 151's duration-keys
# new-text stays contiguous and 151 stays replayable.

OLD_0 = r"""  "power.chargingPhrase9": "Inhaling kilowatts",
"""

NEW_0 = r"""  "power.chargingPhrase9": "Inhaling kilowatts",
  "power.deepSleep": "Deep sleep",
"""

OLD_1 = r"""  "power.durationMinutes": "%1m",
"""

NEW_1 = r"""  "power.durationMinutes": "%1m",
  "power.durationDays": "%1d",
  "power.durationDaysHours": "%1d %2h",
"""

OLD_2 = r"""  "power.shallowSleep": "Last sleep stayed shallow (S0ix %1)",
"""

NEW_2 = r"""  "power.shallowSleep": "Last sleep stayed shallow (S0ix %1)",
  "power.standby": "Stand-by",
"""

OLD_3 = r"""  "power.lastSleep": "Last sleep",
"""

NEW_3 = ""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".battery-history.186.", suffix=".tmp")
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
except FileNotFoundError:
    _die("%s not found in fork output" % target)

# (old, new, label); file order top-to-bottom, applied bottom-to-top so no
# replacement disturbs a later anchor. A new=="" pair is a deletion: done
# when the old text is already gone.
pairs = [
    (OLD_0, NEW_0, 'deepSleep key'),
    (OLD_1, NEW_1, 'durationDays + durationDaysHours keys (after durationMinutes, keeps 151 replayable)'),
    (OLD_2, NEW_2, 'standby key'),
    (OLD_3, NEW_3, 'lastSleep key removed (panel now uses deepSleep)'),

]
applied = 0
out = raw
for old, new, label in reversed(pairs):
    if new == "":
        if old not in out:
            print("%s %s: already present, skipping" % (target, label))
            continue
    elif new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1 (%s)" % (target, out.count(new), label))
        print("%s %s: already present, skipping" % (target, label))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (target, out.count(old), label))
    out = out.replace(old, new, 1)
    applied += 1
    print("patched: %s %s" % (target, label))

if applied:
    _atomic_write(target, out)

# The i18n file must still parse as plain JSON after the key edits.
try:
    json.load(open(target))
except Exception as e:
    _die("shell.json does not parse after the i18n edit: %s" % e)
    for _m, _want in (
        ('"power.deepSleep"', 1),
        ('"power.durationDays"', 1),
        ('"power.durationDaysHours"', 1),
        ('"power.standby"', 1),
        ('"power.lastSleep"', 0),
    ):
        if out.count(_m) != _want:
            _die(target + ": validation marker %r occurs %d times after edit, want exactly %d" % (_m, out.count(_m), _want))

