import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/power/Model.js"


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
    ('// rateFresh is false while the charge rate still dates from before external\n// power arrived. A battery that reports its rate every half minute reads\n// "charging at 0 W" until then, which is not a threshold holding it.\nfunction chargeThresholdActive(device, onBattery, states, rateFresh) {\n  var d = device || {}\n  var s = states || {}\n  if (!(d && d.isPresent && !onBattery)) return false',
     '// rateFresh is false while the charge rate still dates from before external\n// power arrived. A battery that reports its rate every half minute reads\n// "charging at 0 W" until then, which is not a threshold holding it.\nfunction chargeThresholdActive(device, onBattery, states, rateFresh, limitState) {\n  var d = device || {}\n  var s = states || {}\n  if (!(d && d.isPresent && !onBattery)) return false',
     'power Model: chargeThresholdActive takes limitState'),
    ('  if (d.state === s.FullyCharged && fraction < 0.99) return true\n  if (d.state !== s.Charging || fraction >= 0.99) return false\n  if (rateFresh === false) return false\n\n  return Number(d.changeRate || 0) <= 0.2 || Number(d.timeToFull || 0) >= 8 * 60 * 60\n}\n\nfunction batteryIcon(device, onBattery, states, rateFresh) {\n  var d = device || {}\n  if (!d.isPresent) return ""\n\n  var chargingIcons = ["\U000f089c", "\U000f0086", "\U000f0087", "\U000f0088", "\U000f089d", "\U000f0089", "\U000f089e", "\U000f008a", "\U000f008b", "\U000f0085"]\n  var defaultIcons = ["\U000f007a", "\U000f007b", "\U000f007c", "\U000f007d", "\U000f007e", "\U000f007f", "\U000f0080", "\U000f0081", "\U000f0082", "\U000f0079"]\n  var index = Math.max(0, Math.min(9, Math.floor(d.percentage * 10)))\n  var threshold = chargeThresholdActive(d, onBattery, states, rateFresh)\n\n  if (threshold) return defaultIcons[index]\n  if (d.state === states.FullyCharged) return "\U000f0085"',
     '  if (d.state === s.FullyCharged && fraction < 0.99) return true\n  if (d.state !== s.Charging || fraction >= 0.99) return false\n  if (rateFresh === false) return false\n  if (limitState === "off" || limitState === "once") return false\n\n  return Number(d.changeRate || 0) <= 0.2 || Number(d.timeToFull || 0) >= 8 * 60 * 60\n}\n\nfunction batteryIcon(device, onBattery, states, rateFresh, limitState) {\n  var d = device || {}\n  if (!d.isPresent) return ""\n\n  var chargingIcons = ["\U000f089c", "\U000f0086", "\U000f0087", "\U000f0088", "\U000f089d", "\U000f0089", "\U000f089e", "\U000f008a", "\U000f008b", "\U000f0085"]\n  var defaultIcons = ["\U000f007a", "\U000f007b", "\U000f007c", "\U000f007d", "\U000f007e", "\U000f007f", "\U000f0080", "\U000f0081", "\U000f0082", "\U000f0079"]\n  var index = Math.max(0, Math.min(9, Math.floor(d.percentage * 10)))\n  var threshold = chargeThresholdActive(d, onBattery, states, rateFresh, limitState)\n\n  if (threshold) return defaultIcons[index]\n  if (d.state === states.FullyCharged) return "\U000f0085"',
     'power Model: limit off/once never flags threshold + batteryIcon limitState'),
    ('  return defaultIcons[index]\n}\n\nfunction modeLabel(device, onBattery, states, tr, rateFresh) {\n  var t = typeof tr === "function" ? tr : function(key, english) { return english }\n  var d = device || {}\n  if (!d.isPresent) return ""\n\n  var percentage = d.isPresent ? d.percentage : 0\n  if (chargeThresholdActive(d, onBattery, states, rateFresh)) return t("power.threshold", "Threshold")\n  if (onBattery) return t("power.onBattery", "On battery")\n  if (!onBattery && percentage >= 1) return t("power.fullyCharged", "Fully charged")\n  return t("power.charging", "Charging")',
     '  return defaultIcons[index]\n}\n\nfunction modeLabel(device, onBattery, states, tr, rateFresh, limitState) {\n  var t = typeof tr === "function" ? tr : function(key, english) { return english }\n  var d = device || {}\n  if (!d.isPresent) return ""\n\n  var percentage = d.isPresent ? d.percentage : 0\n  if (chargeThresholdActive(d, onBattery, states, rateFresh, limitState)) return t("power.threshold", "Threshold")\n  if (onBattery) return t("power.onBattery", "On battery")\n  if (!onBattery && percentage >= 1) return t("power.fullyCharged", "Fully charged")\n  return t("power.charging", "Charging")',
     'power Model: modeLabel limitState'),
    ('  return value.charAt(0).toUpperCase() + value.slice(1)\n}\n\nif (typeof module !== "undefined") {\n  module.exports = {\n    clampIndex: clampIndex,',
     '  return value.charAt(0).toUpperCase() + value.slice(1)\n}\n\nfunction chargeLimitFraction(batteryInfo) {\n  var info = batteryInfo || {}\n  if (info.limit_mode === "firmware") return 0\n  var n = parseFloat(info.limit_end || "")\n  if (isNaN(n) || n <= 0 || n >= 100) return 0\n  return n / 100\n}\n\nfunction chargeLimitHeader(batteryInfo, tr, fmt) {\n  var t = typeof tr === "function" ? tr : function(key, english) { return english }\n  var info = batteryInfo || {}\n  var title = t("power.chargeLimitSection", "CHARGE LIMIT")\n  if (info.limit_mode === "firmware" || !info.limit_end) return title\n  return title + " · " + localizeReading(info.limit_end + "%", fmt)\n}\n\nfunction formatSleepShort(batteryInfo, fmt) {\n  var info = batteryInfo || {}\n  if (!info.sleep_duration) return ""\n  if (info.sleep_drain_pct_hr) return localizeReading(info.sleep_drain_pct_hr, fmt)\n  if (info.sleep_drain_w) return localizeReading(info.sleep_drain_w, fmt)\n  return info.sleep_duration\n}\n\nfunction formatSleepTooltip(batteryInfo, fmt) {\n  var info = batteryInfo || {}\n  if (!info.sleep_duration) return ""\n  var parts = [info.sleep_duration]\n  if (info.sleep_drain_pct) parts.push("−" + localizeReading(info.sleep_drain_pct, fmt))\n  if (info.sleep_drain_pct_hr) parts.push(localizeReading(info.sleep_drain_pct_hr, fmt))\n  if (info.sleep_drain_w) parts.push(localizeReading(info.sleep_drain_w, fmt))\n  if (info.sleep_mode === "s2idle" && info.sleep_s0ix) parts.push("S0ix " + localizeReading(info.sleep_s0ix, fmt))\n  return parts.join(" · ")\n}\n\nfunction isLowS0ix(batteryInfo) {\n  var info = batteryInfo || {}\n  if (info.sleep_mode !== "s2idle" || !info.sleep_s0ix) return false\n  var n = parseFloat(String(info.sleep_s0ix).replace("%", ""))\n  return !isNaN(n) && n < 80\n}\n\nfunction moveFocus(focusRow, profileIndex, dx, dy, hasLimit, hasTopUp, profileCount) {\n  var rows = []\n  if (hasLimit) rows.push("limit")\n  if (hasLimit && hasTopUp) rows.push("topup")\n  rows.push("profile")\n\n  var rowIdx = rows.indexOf(focusRow)\n  if (rowIdx < 0) rowIdx = rows.length - 1\n  var pIdx = clampIndex(profileIndex, profileCount)\n\n  if (dy !== 0) {\n    if (rows.length > 1) {\n      rowIdx = clampIndex(rowIdx + (dy > 0 ? 1 : -1), rows.length)\n      return { focusRow: rows[rowIdx], profileIndex: pIdx }\n    }\n    return { focusRow: "profile", profileIndex: clampIndex(pIdx + dy, profileCount) }\n  }\n\n  if (dx !== 0 && rows[rowIdx] === "profile") {\n    pIdx = clampIndex(pIdx + dx, profileCount)\n  }\n  return { focusRow: rows[rowIdx], profileIndex: pIdx }\n}\n\nif (typeof module !== "undefined") {\n  module.exports = {\n    clampIndex: clampIndex,',
     'power Model: charge-limit + sleep + moveFocus helpers'),
    ('    batteryIcon: batteryIcon,\n    modeLabel: modeLabel,\n    profileLabel: profileLabel,\n    localizeReading: localizeReading\n  }\n}',
     '    batteryIcon: batteryIcon,\n    modeLabel: modeLabel,\n    profileLabel: profileLabel,\n    localizeReading: localizeReading,\n    chargeLimitFraction: chargeLimitFraction,\n    chargeLimitHeader: chargeLimitHeader,\n    formatSleepShort: formatSleepShort,\n    formatSleepTooltip: formatSleepTooltip,\n    isLowS0ix: isLowS0ix,\n    moveFocus: moveFocus\n  }\n}',
     'power Model: export new helpers'),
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
if 'chargeLimitFraction' not in text:
    _die("marker missing after edit: chargeLimitFraction")
if 'formatSleepTooltip' not in text:
    _die("marker missing after edit: formatSleepTooltip")
if 'isLowS0ix' not in text:
    _die("marker missing after edit: isLowS0ix")
if 'moveFocus' not in text:
    _die("marker missing after edit: moveFocus")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
