import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/services/battery/Service.qml"

# Upstream PR #22209 (0b21a490f): the usage tally is saved when the hour,
# power source, screen or whole-percent level changes (or every 5
# minutes), so a compositor tear-down on shutdown does not drop an
# unfinished hour of charging or usage.

OLD_0 = r"""  // Hourly screen-on, plugged-in and battery level tallies for the power
  // panel's last 24 hours (BatteryModel.recordUsage). Tallied in memory on the
  // battery check below and saved when the hour, the power source or the
  // screen changes, so the disk is written a few times an hour at most.
  // hexciri-brightness-display reports the screen turning off and on.
  property var usage: ({})
  property var usageHeld: null
  property bool screenOn: true
"""

NEW_0 = r"""  // Hourly screen-on, plugged-in and battery level tallies for the power
  // panel's last 24 hours (BatteryModel.recordUsage). Tallied in memory on the
  // battery check below and saved when the hour, power source, screen or
  // whole-percent level changes (or every 5 minutes), so a compositor tear-down
  // on shutdown does not drop an unfinished hour of charging or usage.
  // hexciri-brightness-display reports the screen turning off and on.
  property var usage: ({})
  property var usageHeld: null
  property real usageSavedAt: 0
  property real usageSavedLevel: -1
  property bool screenOn: true
"""

OLD_1 = r"""    var now = { at: Math.floor(Date.now() / 1000), plugged: !UPower.onBattery, screenOn: screenOn, level: level }
    var newHour = !usageHeld || Math.floor(now.at / 3600) !== Math.floor(usageHeld.at / 3600)
    usage = BatteryModel.recordUsage(usage, usageHeld, now, 90)
    usageHeld = now
    if (save || newHour) usageFile.setText(JSON.stringify(usage) + "\n")
"""

NEW_1 = r"""    var now = { at: Math.floor(Date.now() / 1000), plugged: !UPower.onBattery, screenOn: screenOn, level: level }
    var persist = BatteryModel.shouldSaveUsage(usageSavedAt, usageSavedLevel, now, save)
    usage = BatteryModel.recordUsage(usage, usageHeld, now, 90)
    usageHeld = now
    if (persist) {
      usageSavedAt = now.at
      usageSavedLevel = now.level
      usageFile.setText(JSON.stringify(usage) + "\n")
    }
"""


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
    (OLD_0, NEW_0, 'usage persists on level change / 5-min interval + saved-state props'),
    (OLD_1, NEW_1, 'recordUsage persists via shouldSaveUsage, remembers saved at/level'),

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
    for _m, _want in (
        ('property real usageSavedAt: 0', 1),
        ('property real usageSavedLevel: -1', 1),
        ('BatteryModel.shouldSaveUsage(usageSavedAt, usageSavedLevel, now, save)', 1),
        ('newHour', 0),
    ):
        if out.count(_m) != _want:
            _die(target + ": validation marker %r occurs %d times after edit, want exactly %d" % (_m, out.count(_m), _want))

