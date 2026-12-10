import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/services/battery/BatteryModel.js"

# Upstream PR #22209 (0b21a490f): persist usage history whenever the level
# moves a whole percent, the hour rolls over, or 5 minutes pass, so a
# Wayland disconnect on shutdown cannot drop up to an hour of charging
# or usage (without jitter-writing at x.5% rounding boundaries).

OLD_0 = r"""  return next
}

if (typeof module"""

NEW_0 = r"""  return next
}

// Persist whenever the battery level moves by at least 1 percentage point,
// the hour rolls over, or 5 minutes pass so a Wayland disconnect on shutdown
// cannot drop up to an hour of charging or usage (without jitter-writing at
// x.5% rounding boundaries).
function shouldSaveUsage(savedAt, savedLevel, now, force) {
  if (force || !savedAt) return true
  if (Math.floor(now.at / 3600) !== Math.floor(savedAt / 3600)) return true
  if (Math.abs(now.level - savedLevel) >= 1) return true
  return now.at - savedAt >= 300
}

if (typeof module"""

OLD_1 = r"""    recordUsage: recordUsage,
    shouldDismissLowBatteryWarning: shouldDismissLowBatteryWarning,"""

NEW_1 = r"""    recordUsage: recordUsage,
    shouldSaveUsage: shouldSaveUsage,
    shouldDismissLowBatteryWarning: shouldDismissLowBatteryWarning,"""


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
    (OLD_0, NEW_0, 'shouldSaveUsage: persist on 1% change, hour rollover, 5-min interval'),
    (OLD_1, NEW_1, 'export shouldSaveUsage'),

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
        ('function shouldSaveUsage(savedAt, savedLevel, now, force) {', 1),
        ('    shouldSaveUsage: shouldSaveUsage,', 1),
    ):
        if out.count(_m) != _want:
            _die(target + ": validation marker %r occurs %d times after edit, want exactly %d" % (_m, out.count(_m), _want))

