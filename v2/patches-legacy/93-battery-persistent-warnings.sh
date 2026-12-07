#!/usr/bin/env bash
# Hexciri fork patch 93: keep low-battery warnings visible and audible.
# Forward-port of omarchy PR #20286 ("Keep low-battery warnings visible
# and audible", open), reworked ONTO patch 92.
#
# What it does (PR behavior, unchanged): the low-battery notification is
# sent --transient at critical urgency with no expiry timeout (it stays
# visible in-session instead of expiring after 30 s, and is never
# restored after a shell restart), the battery-low warning sound hook
# ships enabled by default, and the service dismisses the visible
# warning when the battery starts charging or recovers above 20%,
# re-arming the warning for the next discharge.
#
# The rework (signature conflict, merged by hand): #20286 was branched
# before #20264, so upstream's version uses the OLD single-threshold
# state: batteryThreshold / persisted.notifiedLowBattery. Patch 92
# renamed those to batteryThresholds [20, 10] /
# persisted.lowBatteryWarnedAt, and the same functions are touched by
# both PRs, so the upstream #20286 hunks cannot apply as-is. The merge:
# - BatteryModel.js keeps 92's multi-threshold shouldWarnLowBattery
#   untouched and adds 93's two new pure functions after it
#   (shouldDismissLowBatteryWarning, shouldRearmLowBatteryWarning).
# - Service.qml keeps 92's persisted lowBatteryWarnedAt latch and adds
#   93's persisted lowBatteryWarningVisible alongside it, plus the
#   recovery threshold (20, the top of 92's thresholds) and the
#   dismiss process. Dismiss on charge re-arms by resetting warnedAt
#   to 0, so the next discharge warns fresh at 20; dismiss on recovery
#   above 20% needs no reset because 92's warn function already drops
#   warnedAt to 0 once the level climbs above the warned threshold.
# - bin/hexciri-battery-low and the new bin/hexciri-battery-low-dismiss
#   are 93's, unchanged apart from the rename map.
#
# Fork adaptations:
# - Names follow the installer's rename map (omarchy -> hexciri):
#   omarchy-battery-low-dismiss becomes hexciri-battery-low-dismiss,
#   omarchy-notification-send/dismiss and omarchy-i18n become their
#   hexciri- forms, omarchy-cmd-present in the hook becomes
#   hexciri-cmd-present. The `# omarchy:summary` / `# omarchy:hidden`
#   metadata comments stay verbatim, like patch 55's new bin.
# - The default hook is staged as a fork file under
#   config/hexciri/hooks/battery-low.d/play-warning-sound (the fork
#   never copies config/omarchy/hooks/, so there is no sample file to
#   rename in place); the existing placement copy puts it at
#   /usr/share/hexciri/config/hexciri/hooks/battery-low.d/ on install.
# - No hidden dependency beyond #20264: --transient already exists in
#   the pin's hexciri-notification-send and hexciri-notification-dismiss
#   already exists at the pin (both verified against 94a8c3c).
# - Skipped from the PR: test/shell.d/battery-test.sh (test/ is not in
#   FORK_OUT; the sim replays the PR's bin-level assertions with stub
#   bins and the model assertions with node, see the README section).
#
# Migration equivalent (patch 72's shape -- the fork has no migrations
# runner): upstream migrations/1795704847.sh copies the default hook
# to the user's hook dir when the user has none. This patch does that
# copy itself at update time, idempotently: an existing user hook (or
# symlink) is never overwritten. A user who deleted the hook on
# purpose gets it back on the next update, same as upstream's
# migration; delete it again after the update to keep it off.
#
# Requires patch 92: this patch dies loudly when 92's batteryThresholds
# / lowBatteryWarnedAt markers are absent (wrong order, or 92 skipped).
#
# Standalone: bash v2/patches/93-battery-persistent-warnings.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. HEXCIRI_HOME overrides
#   $HOME for the hook copy (sim only). Idempotent: re-running on an
#   already-patched tree prints "already present, skipping" and changes
#   nothing. A present file with different content dies rather than
#   clobbering it.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "93-battery-persistent-warnings.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "93-battery-persistent-warnings.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}

_BATTERY_MODEL="$FORK_OUT/shell/plugins/services/battery/BatteryModel.js"
_BATTERY_SERVICE="$FORK_OUT/shell/plugins/services/battery/Service.qml"
_BATTERY_LOW="$FORK_OUT/bin/hexciri-battery-low"
[ -f "$_BATTERY_MODEL" ] || die "BatteryModel.js not found in fork output: $_BATTERY_MODEL"
[ -f "$_BATTERY_SERVICE" ] || die "battery Service.qml not found in fork output: $_BATTERY_SERVICE"
[ -f "$_BATTERY_LOW" ] || die "bin/hexciri-battery-low not found in fork output: $_BATTERY_LOW"
# Patch 92 must already be in the tree: 93's anchors key on its
# batteryThresholds / lowBatteryWarnedAt / pendingWarningLevel state.
grep -q 'batteryThresholds: \[20, 10\]' "$_BATTERY_SERVICE" || die "patch 92 not applied: batteryThresholds [20, 10] missing from Service.qml (run patches in MANIFEST order)"
grep -q 'lowBatteryWarnedAt' "$_BATTERY_SERVICE" || die "patch 92 not applied: lowBatteryWarnedAt missing from Service.qml"
grep -q 'pendingWarningLevel' "$_BATTERY_SERVICE" || die "patch 92 not applied: pendingWarningLevel missing from Service.qml"
grep -q 'warnedAt' "$_BATTERY_MODEL" || die "patch 92 not applied: warnedAt missing from BatteryModel.js"

# --- 1. BatteryModel.js: dismiss + re-arm helpers (PR #20286, onto 92) ---
step "Adding low-battery dismiss + re-arm helpers (BatteryModel.js)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 93 BatteryModel.js edit failed"; }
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
    ('  return { level: level, notify: notify, warnedAt: warned }\n'
     '}\n'
     '\n'
     'function parseActiveProfile(text) {',
     '  return { level: level, notify: notify, warnedAt: warned }\n'
     '}\n'
     '\n'
     'function shouldDismissLowBatteryWarning(device, dischargingState, warningVisible, recoveryThreshold) {\n'
     '  if (!warningVisible || !device || !device.isPresent) return false\n'
     '  return !isDischarging(device, dischargingState) || batteryPercentage(device) > recoveryThreshold\n'
     '}\n'
     '\n'
     'function shouldRearmLowBatteryWarning(device, dischargingState) {\n'
     '  return !!(device && device.isPresent && !isDischarging(device, dischargingState))\n'
     '}\n'
     '\n'
     'function parseActiveProfile(text) {',
     'BatteryModel: shouldDismiss/shouldRearmLowBatteryWarning'),
    ('    profileAfterRead: profileAfterRead,\n'
     '    shouldRearmChargeLimit: shouldRearmChargeLimit\n'
     '  }',
     '    profileAfterRead: profileAfterRead,\n'
     '    shouldRearmChargeLimit: shouldRearmChargeLimit,\n'
     '    shouldDismissLowBatteryWarning: shouldDismissLowBatteryWarning,\n'
     '    shouldRearmLowBatteryWarning: shouldRearmLowBatteryWarning\n'
     '  }',
     'BatteryModel: export dismiss + re-arm helpers'),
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
for marker in ('shouldDismissLowBatteryWarning', 'shouldRearmLowBatteryWarning'):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if 'notifiedLowBattery' in text:
    _die("marker present after edit: notifiedLowBattery (patch 92 state lost)")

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

# --- 2. bin/hexciri-battery-low: critical + transient, no expiry ---
# The glyph in the -g argument is copied never: all three replacements
# key on text around it, so the private-use glyph byte is never retyped.
step "Making the low-battery warning critical + transient"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 93 hexciri-battery-low edit failed"; }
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
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

bash -n "$_BATTERY_LOW" || die "bash -n failed on bin/hexciri-battery-low"

# --- 3. New bin hexciri-battery-low-dismiss ---
step "Staging battery-low dismiss bin"
install_new_file "bin/hexciri-battery-low-dismiss" 755 <<'HEXCIRI_EOF_BATTERY_LOW_DISMISS'
#!/bin/bash

# omarchy:summary=Dismiss the resolved low-battery warning
# omarchy:hidden=true

set -euo pipefail

hexciri-notification-dismiss "$(hexciri-i18n battery.lowTitle)"
HEXCIRI_EOF_BATTERY_LOW_DISMISS

# --- 4. Default warning-sound hook (enabled, no longer .sample) ---
step "Staging default battery-low warning-sound hook"
install_new_file "config/hexciri/hooks/battery-low.d/play-warning-sound" 644 <<'HEXCIRI_EOF_WARNING_SOUND'
#!/bin/bash

# This hook is called with the current battery percentage when the low battery
# notification is sent.

SOUND_FILE="/usr/share/sounds/freedesktop/stereo/dialog-warning.oga"

if hexciri-cmd-present pw-play && [[ -f $SOUND_FILE ]]; then
  pw-play "$SOUND_FILE" >/dev/null 2>&1
fi
HEXCIRI_EOF_WARNING_SOUND

bash -n "$FORK_OUT/bin/hexciri-battery-low-dismiss" || die "bash -n failed on bin/hexciri-battery-low-dismiss"
bash -n "$FORK_OUT/config/hexciri/hooks/battery-low.d/play-warning-sound" || die "bash -n failed on staged play-warning-sound hook"
# The only omarchy strings in the dismiss bin are the # omarchy: metadata
# comments, which stay verbatim by the patch 55 precedent.
_omarchy_left="$(grep -n 'omarchy' "$FORK_OUT/bin/hexciri-battery-low-dismiss" | grep -v '^.*# omarchy:' || true)"
[ -z "$_omarchy_left" ] || die "unexpected omarchy reference in hexciri-battery-low-dismiss: $_omarchy_left"
unset _omarchy_left
grep -q 'hexciri-cmd-present pw-play' "$FORK_OUT/config/hexciri/hooks/battery-low.d/play-warning-sound" || die "staged warning-sound hook lost hexciri-cmd-present pw-play"

# --- 5. Service.qml: dismiss on charge/recovery, re-arm (onto 92) ---
step "Dismissing resolved warnings + re-arming (Service.qml)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 93 Service.qml edit failed"; }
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
    ('  readonly property var batteryThresholds: [20, 10]\n'
     '  property string pendingPowerSource: ""\n'
     "  // A warning that came due while the last one's hooks were still running.\n"
     '  property int pendingWarningLevel: -1',
     '  readonly property var batteryThresholds: [20, 10]\n'
     '  readonly property int lowBatteryWarningRecoveryThreshold: 20\n'
     '  property string pendingPowerSource: ""\n'
     "  // A warning that came due while the last one's hooks were still running.\n"
     '  property int pendingWarningLevel: -1\n'
     '  property bool warningDismissRearmRequested: false',
     'battery service: recovery threshold + dismiss re-arm flag'),
    ('    property int lowBatteryWarnedAt: 0\n'
     '  }',
     '    property int lowBatteryWarnedAt: 0\n'
     '    property bool lowBatteryWarningVisible: false\n'
     '  }',
     'battery service: persisted lowBatteryWarningVisible'),
    ('    var state = BatteryModel.shouldWarnLowBattery(UPower.displayDevice, UPowerDeviceState.Discharging, batteryThresholds, persisted.lowBatteryWarnedAt)\n'
     '    persisted.lowBatteryWarnedAt = state.warnedAt\n'
     '    if (state.notify) sendLowBatteryWarning(state.level)',
     '    var state = BatteryModel.shouldWarnLowBattery(UPower.displayDevice, UPowerDeviceState.Discharging, batteryThresholds, persisted.lowBatteryWarnedAt)\n'
     '    persisted.lowBatteryWarnedAt = state.warnedAt\n'
     '    if (state.notify) sendLowBatteryWarning(state.level)\n'
     '    var shouldDismissWarning = BatteryModel.shouldDismissLowBatteryWarning(UPower.displayDevice, UPowerDeviceState.Discharging, persisted.lowBatteryWarningVisible, lowBatteryWarningRecoveryThreshold)\n'
     '    if (shouldDismissWarning && !warningDismissProcess.running) {\n'
     '      warningDismissRearmRequested = warningDismissRearmRequested || BatteryModel.shouldRearmLowBatteryWarning(UPower.displayDevice, UPowerDeviceState.Discharging)\n'
     '      warningDismissProcess.running = true\n'
     '    }',
     'battery service: dismiss the visible warning on charge/recovery'),
    ('      "hexciri-battery-low",\n'
     '      String(level)\n'
     '    ]\n'
     '    warningProcess.running = true',
     '      "hexciri-battery-low",\n'
     '      String(level)\n'
     '    ]\n'
     '    persisted.lowBatteryWarningVisible = true\n'
     '    warningProcess.running = true',
     'battery service: mark the warning visible when sent'),
    ('      root.sendLowBatteryWarning(level)\n'
     '    }\n'
     '  }\n'
     '\n'
     '  Process {\n'
     '    id: chargeLimitProcess',
     '      root.sendLowBatteryWarning(level)\n'
     '    }\n'
     '  }\n'
     '\n'
     '  Process {\n'
     '    id: warningDismissProcess\n'
     '    command: ["hexciri-battery-low-dismiss"]\n'
     '    onExited: function(exitCode, exitStatus) {\n'
     '      if (exitCode === 0) {\n'
     '        persisted.lowBatteryWarningVisible = false\n'
     '        if (root.warningDismissRearmRequested) {\n'
     '          persisted.lowBatteryWarnedAt = 0\n'
     '          root.warningDismissRearmRequested = false\n'
     '          Qt.callLater(root.checkBattery)\n'
     '        }\n'
     '      }\n'
     '    }\n'
     '  }\n'
     '\n'
     '  Process {\n'
     '    id: chargeLimitProcess',
     'battery service: warning dismiss process'),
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
for marker in ('lowBatteryWarningRecoveryThreshold', 'warningDismissRearmRequested',
               'lowBatteryWarningVisible', 'warningDismissProcess',
               'shouldDismissLowBatteryWarning', 'shouldRearmLowBatteryWarning'):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
for marker in ('batteryThresholds', 'lowBatteryWarnedAt', 'pendingWarningLevel',
               'chargeLimitProcess', 'topUpOnceFile'):
    if marker not in text:
        _die("marker lost after edit (patch 92 / 55 state damaged): %s" % marker)
if 'notifiedLowBattery' in text:
    _die("marker present after edit: notifiedLowBattery (pre-92 state)")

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

# --- 6. Migration equivalent: enable the default sound hook (patch 72 shape) ---
# Upstream migrations/1795704847.sh copies the default hook to the user
# dir when the user has none. The fork has no migrations runner, so this
# patch does the copy at update time. An existing user hook (or symlink)
# is never overwritten; a missing $HOME only warns and skips the copy.
step "Enabling the default battery-low warning sound"
_HOOK_SRC="$FORK_OUT/config/hexciri/hooks/battery-low.d/play-warning-sound"
_HOOK_HOME="${HEXCIRI_HOME:-${HOME:-}}"
if [ -z "$_HOOK_HOME" ]; then
  warn "no HOME, default battery-low sound hook not installed (copy by hand: cp /usr/share/hexciri/config/hexciri/hooks/battery-low.d/play-warning-sound ~/.config/hexciri/hooks/battery-low.d/play-warning-sound)"
elif [ -e "$_HOOK_HOME/.config/hexciri/hooks/battery-low.d/play-warning-sound" ] || [ -L "$_HOOK_HOME/.config/hexciri/hooks/battery-low.d/play-warning-sound" ]; then
  printf 'battery-low hook already present, skipping\n' >>"$_patch_log"
elif [ -f "$_HOOK_SRC" ]; then
  mkdir -p "$_HOOK_HOME/.config/hexciri/hooks/battery-low.d"
  if cp -- "$_HOOK_SRC" "$_HOOK_HOME/.config/hexciri/hooks/battery-low.d/play-warning-sound"; then
    printf 'patched: enabled default battery-low warning-sound hook in %s\n' "$_HOOK_HOME/.config/hexciri/hooks/battery-low.d/play-warning-sound" >>"$_patch_log"
  else
    warn "could not install the default battery-low sound hook, warnings stay silent until it is copied by hand"
  fi
else
  warn "staged default battery-low sound hook missing, warnings stay silent until it is copied by hand"
fi
unset _HOOK_SRC _HOOK_HOME

# --- validation: 92 + 55 state intact, 93 state present ---
grep -q 'batteryThresholds: \[20, 10\]' "$_BATTERY_SERVICE" || die "Service.qml lost batteryThresholds [20, 10] (patch 92 state)"
grep -q 'lowBatteryWarnedAt' "$_BATTERY_SERVICE" || die "Service.qml lost lowBatteryWarnedAt (patch 92 state)"
grep -q 'pendingWarningLevel' "$_BATTERY_SERVICE" || die "Service.qml lost pendingWarningLevel (patch 92 state)"
grep -q 'lowBatteryWarningVisible' "$_BATTERY_SERVICE" || die "Service.qml lost lowBatteryWarningVisible"
grep -q 'warningDismissProcess' "$_BATTERY_SERVICE" || die "Service.qml lost warningDismissProcess"
grep -q 'shouldRearmChargeLimit' "$_BATTERY_MODEL" || die "patch 55 shouldRearmChargeLimit lost from BatteryModel.js"
grep -q 'chargeLimitProcess' "$_BATTERY_SERVICE" || die "patch 55 chargeLimitProcess lost from Service.qml"
grep -q -- '--transient' "$_BATTERY_LOW" || die "hexciri-battery-low lost --transient"
grep -q -- '-u critical' "$_BATTERY_LOW" || die "hexciri-battery-low lost -u critical"
grep -q -- '-t 30000' "$_BATTERY_LOW" && die "hexciri-battery-low still sets -t 30000"
grep -q 'hexciri-hook battery-low' "$_BATTERY_LOW" || die "hexciri-battery-low lost its hook call"
[ -x "$FORK_OUT/bin/hexciri-battery-low-dismiss" ] || die "hexciri-battery-low-dismiss is not executable"
[ -f "$FORK_OUT/config/hexciri/hooks/battery-low.d/play-warning-sound" ] || die "staged play-warning-sound hook missing"

printf 'battery persistent warnings patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 93: low-battery warnings stay visible + audible, dismissed on charge/recovery (PR #20286 reworked onto 92)"
