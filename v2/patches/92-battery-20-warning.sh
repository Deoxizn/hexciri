#!/usr/bin/env bash
# Hexciri fork patch 92: warn about a low battery at 20% as well as 10%.
# Forward-port of omarchy PR #20264 ("Warn about a low battery at 20% as
# well as 10%", open).
#
# What it does (PR behavior, unchanged): the battery service warns once at
# each threshold while discharging, [20, 10], instead of once at 10%.
# 20 is UPower's own PercentageLow, so a pack that cuts out above 10%
# still gets a warning. The latch is the lowest threshold already warned
# at (persisted lowBatteryWarnedAt, 0 for none): falling through 20 then
# 10 warns at both, an AC flap at a threshold warns once, and climbing
# back above a threshold re-arms that one and those below it. A warning
# that comes due while the last one's hooks are still running is queued
# in pendingWarningLevel and sent when the warning process exits,
# instead of being dropped.
#
# Fork adaptations:
# - No renames: the touched code has no omarchy strings (the bin name in
#   Service.qml is already hexciri-battery-low after the installer's
#   rename step, and the anchors below key on that renamed form).
# - Patch 55 already edited both files (charge-limit re-arm in
#   BatteryModel.js, top-up-once in Service.qml), so the anchors below
#   key on the post-55 live text: the warningProcess block sits next to
#   55's chargeLimitProcess, and the persisted block is followed by 55's
#   WatchedFile. A preflight check dies loudly when 55's markers are
#   absent instead of editing the wrong file. None of 55's edits are
#   touched or reordered.
# - Skipped from the PR: test/shell.d/battery-test.sh (test/ is not in
#   FORK_OUT; the sim replays the PR's assertions against the patched
#   BatteryModel.js with node, see the README section).
#
# Must land BEFORE patch 93: 93 reworks this file's warning state again
# (dismiss on charge/recovery, re-arm), and its anchors key on the
# batteryThresholds / lowBatteryWarnedAt names introduced here.
#
# Standalone: bash v2/patches/92-battery-20-warning.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "92-battery-20-warning.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "92-battery-20-warning.sh: $1" >&2; exit 1; }
CHANGED=0

_BATTERY_MODEL="$FORK_OUT/shell/plugins/services/battery/BatteryModel.js"
_BATTERY_SERVICE="$FORK_OUT/shell/plugins/services/battery/Service.qml"
[ -f "$_BATTERY_MODEL" ] || die "BatteryModel.js not found in fork output: $_BATTERY_MODEL"
[ -f "$_BATTERY_SERVICE" ] || die "battery Service.qml not found in fork output: $_BATTERY_SERVICE"
# Patch 55's battery edits must already be in the tree: 92's anchors key
# on its chargeLimitProcess / WatchedFile neighbours.
grep -q 'chargeLimitProcess' "$_BATTERY_SERVICE" || die "patch 55 battery service edits not present in Service.qml (chargeLimitProcess missing)"
grep -q 'shouldRearmChargeLimit' "$_BATTERY_MODEL" || die "patch 55 battery model edits not present in BatteryModel.js (shouldRearmChargeLimit missing)"

# --- 1. BatteryModel.js: warn once per threshold (PR #20264) ---
step "Warning at 20% as well as 10% (BatteryModel.js)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 92 BatteryModel.js edit failed"; }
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
    ('function shouldWarnLowBattery(device, dischargingState, threshold, alreadyNotified) {\n'
     '  var level = batteryPercentage(device)\n'
     '  if (level < 0) return { level: level, notify: false, notifiedLowBattery: !!alreadyNotified }\n'
     '\n'
     '  var low = isDischarging(device, dischargingState) && level <= threshold\n'
     '  return {\n'
     '    level: level,\n'
     '    notify: low && !alreadyNotified,\n'
     '    notifiedLowBattery: level <= threshold && !!(alreadyNotified || low)\n'
     '  }\n'
     '}',
     '// Warn once at each threshold the battery falls to while discharging. warnedAt is the lowest\n'
     '// threshold already warned at (0 for none). Charging does not re-arm it, so an AC flap at a\n'
     '// threshold warns once; climbing back above a threshold re-arms that one and those below it.\n'
     'function shouldWarnLowBattery(device, dischargingState, thresholds, warnedAt) {\n'
     '  var warned = Number(warnedAt) || 0\n'
     '  var level = batteryPercentage(device)\n'
     '  if (level < 0) return { level: level, notify: false, warnedAt: warned }\n'
     '\n'
     '  // The lowest threshold the level is at or under, or 0 when above them all.\n'
     '  var reached = 0\n'
     '  for (var i = 0; i < thresholds.length; i++)\n'
     '    if (level <= thresholds[i] && (!reached || thresholds[i] < reached)) reached = thresholds[i]\n'
     '\n'
     '  if (warned && level > warned) warned = reached\n'
     '\n'
     '  var notify = isDischarging(device, dischargingState) && reached > 0 && (!warned || reached < warned)\n'
     '  if (notify) warned = reached\n'
     '  return { level: level, notify: notify, warnedAt: warned }\n'
     '}',
     'BatteryModel: multi-threshold shouldWarnLowBattery'),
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
if 'notifiedLowBattery' in text:
    _die("marker still present after edit: notifiedLowBattery")
if 'warnedAt' not in text:
    _die("marker missing after edit: warnedAt")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

node --check "$_BATTERY_MODEL" || die "node --check failed on shell/plugins/services/battery/BatteryModel.js"

# --- 2. Service.qml: thresholds [20, 10], persisted latch, queued warnings ---
step "Warning at 20% as well as 10% (Service.qml)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 92 Service.qml edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/services/battery/Service.qml"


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
    ('  readonly property int batteryThreshold: 10\n'
     '  property string pendingPowerSource: ""',
     '  // 20 is UPower\'s own PercentageLow, so a pack that cuts out above 10% still gets a warning.\n'
     '  readonly property var batteryThresholds: [20, 10]\n'
     '  property string pendingPowerSource: ""\n'
     '  // A warning that came due while the last one\'s hooks were still running.\n'
     '  property int pendingWarningLevel: -1',
     'battery service: batteryThresholds [20, 10] + pendingWarningLevel'),
    ('    property bool notifiedLowBattery: false\n'
     '  }\n'
     '\n'
     '  WatchedFile {',
     '    property int lowBatteryWarnedAt: 0\n'
     '  }\n'
     '\n'
     '  WatchedFile {',
     'battery service: persisted lowBatteryWarnedAt'),
    ('    var state = BatteryModel.shouldWarnLowBattery(UPower.displayDevice, UPowerDeviceState.Discharging, batteryThreshold, persisted.notifiedLowBattery)\n'
     '    persisted.notifiedLowBattery = state.notifiedLowBattery\n'
     '    if (state.notify) sendLowBatteryWarning(state.level)',
     '    var state = BatteryModel.shouldWarnLowBattery(UPower.displayDevice, UPowerDeviceState.Discharging, batteryThresholds, persisted.lowBatteryWarnedAt)\n'
     '    persisted.lowBatteryWarnedAt = state.warnedAt\n'
     '    if (state.notify) sendLowBatteryWarning(state.level)',
     'battery service: checkBattery uses thresholds + warnedAt'),
    ('    if (warningProcess.running) return\n'
     '    warningProcess.command = [\n'
     '      "hexciri-battery-low",',
     '    if (warningProcess.running) {\n'
     '      pendingWarningLevel = level\n'
     '      return\n'
     '    }\n'
     '    warningProcess.command = [\n'
     '      "hexciri-battery-low",',
     'battery service: queue a warning that comes due while one is running'),
    ('  Process { id: warningProcess }\n'
     '\n'
     '  Process {\n'
     '    id: chargeLimitProcess',
     '  Process {\n'
     '    id: warningProcess\n'
     '    onExited: {\n'
     '      if (root.pendingWarningLevel < 0) return\n'
     '      var level = root.pendingWarningLevel\n'
     '      root.pendingWarningLevel = -1\n'
     '      root.sendLowBatteryWarning(level)\n'
     '    }\n'
     '  }\n'
     '\n'
     '  Process {\n'
     '    id: chargeLimitProcess',
     'battery service: drain the queued warning when the process exits'),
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
if 'notifiedLowBattery' in text:
    _die("marker still present after edit: notifiedLowBattery")
if 'batteryThreshold:' in text:
    _die("marker still present after edit: batteryThreshold:")
for marker in ('batteryThresholds', 'lowBatteryWarnedAt', 'pendingWarningLevel'):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation: no single-threshold state may survive in either file ---
grep -q 'notifiedLowBattery' "$_BATTERY_MODEL" "$_BATTERY_SERVICE" && die "notifiedLowBattery survived in the battery service files"
grep -q 'batteryThreshold:' "$_BATTERY_SERVICE" && die "single batteryThreshold: survived in Service.qml"
grep -q 'batteryThresholds: \[20, 10\]' "$_BATTERY_SERVICE" || die "Service.qml lost batteryThresholds [20, 10]"
grep -q 'lowBatteryWarnedAt: 0' "$_BATTERY_SERVICE" || die "Service.qml lost persisted lowBatteryWarnedAt"
grep -q 'pendingWarningLevel' "$_BATTERY_SERVICE" || die "Service.qml lost pendingWarningLevel"
# 55's charge-limit edits must be untouched by this patch.
grep -q 'shouldRearmChargeLimit' "$_BATTERY_MODEL" || die "patch 55 shouldRearmChargeLimit lost from BatteryModel.js"
grep -q 'chargeLimitProcess' "$_BATTERY_SERVICE" || die "patch 55 chargeLimitProcess lost from Service.qml"
grep -q 'topUpOnceFile' "$_BATTERY_SERVICE" || die "patch 55 topUpOnceFile lost from Service.qml"

printf 'battery 20%% warning patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 92: low-battery warning at 20% as well as 10% (PR #20264; one warning per threshold per discharge)"
