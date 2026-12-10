import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/power/Model.js"

# Upstream PR #22209 (0b21a490f): the sleep short value prefers the watt
# drain (it is what the Stand-by estimate divides by); the new
# formatStandbyRemaining renders the estimate as minutes/hours/days.

OLD_0 = r"""function formatSleepShort(batteryInfo, fmt) {
  var info = batteryInfo || {}
  if (!info.sleep_duration) return ""
  if (info.sleep_drain_pct_hr) return localizeReading(info.sleep_drain_pct_hr, fmt)
  if (info.sleep_drain_w) return localizeReading(info.sleep_drain_w, fmt)
  return info.sleep_duration
}
"""

NEW_0 = r"""function formatSleepShort(batteryInfo, fmt) {
  var info = batteryInfo || {}
  if (!info.sleep_duration) return ""
  if (info.sleep_drain_w) return localizeReading(info.sleep_drain_w, fmt)
  if (info.sleep_drain_pct_hr) return localizeReading(info.sleep_drain_pct_hr, fmt)
  return info.sleep_duration
}
"""

OLD_1 = r"""}

function moveFocus"""

NEW_1 = r"""}

function formatStandbyRemaining(batteryInfo, tr, fmt) {
  var info = batteryInfo || {}
  var hours = parseFloat(info.sleep_standby_hours || "")
  if (isNaN(hours) || hours <= 0) return ""
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  var f = typeof fmt === "function" ? fmt : function(v) { return String(v) }
  var rounded = Math.round(hours)
  if (rounded < 1) {
    var minutes = Math.max(1, Math.round(hours * 60))
    return t("power.durationMinutes", "%1m").replace("%1", f(minutes))
  }
  if (rounded < 24) return t("power.durationHours", "%1h").replace("%1", f(rounded))
  var days = Math.floor(rounded / 24)
  var remHours = rounded % 24
  if (remHours === 0) return t("power.durationDays", "%1d").replace("%1", f(days))
  return t("power.durationDaysHours", "%1d %2h").replace("%1", f(days)).replace("%2", f(remHours))
}

function moveFocus"""

OLD_2 = r"""    formatSleepTooltip: formatSleepTooltip,
    isLowS0ix: isLowS0ix,"""

NEW_2 = r"""    formatSleepTooltip: formatSleepTooltip,
    formatStandbyRemaining: formatStandbyRemaining,
    isLowS0ix: isLowS0ix,"""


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
    (OLD_0, NEW_0, 'formatSleepShort prefers drain watts over %/h'),
    (OLD_1, NEW_1, 'formatStandbyRemaining (minutes/hours/days)'),
    (OLD_2, NEW_2, 'export formatStandbyRemaining'),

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
        ('function formatStandbyRemaining(batteryInfo, tr, fmt) {', 1),
        ('    formatStandbyRemaining: formatStandbyRemaining,', 1),
        ('if (info.sleep_drain_w) return localizeReading(info.sleep_drain_w, fmt)\n  if (info.sleep_drain_pct_hr)', 1),
    ):
        if out.count(_m) != _want:
            _die(target + ": validation marker %r occurs %d times after edit, want exactly %d" % (_m, out.count(_m), _want))

