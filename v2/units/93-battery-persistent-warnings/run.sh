#!/usr/bin/env bash
# Unit 93-battery-persistent-warnings: Low-battery warnings stay visible + audible, dismissed on charge/recovery (upstream PR #20286 reworked onto 92). (legacy patch 93).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-93}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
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


CHANGED=0
step "Applying Low-battery warnings stay visible + audible, dismissed on charge/recovery (unit 93)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
node --check "$_BATTERY_MODEL" || die "node --check failed on shell/plugins/services/battery/BatteryModel.js"

bash -n "$_BATTERY_LOW" || die "bash -n failed on bin/hexciri-battery-low"

bash -n "$FORK_OUT/bin/hexciri-battery-low-dismiss" || die "bash -n failed on bin/hexciri-battery-low-dismiss"
bash -n "$FORK_OUT/config/hexciri/hooks/battery-low.d/play-warning-sound" || die "bash -n failed on staged play-warning-sound hook"
# The only omarchy strings in the dismiss bin are the # omarchy: metadata
# comments, which stay verbatim by the patch 55 precedent.
_omarchy_left="$(grep -n 'omarchy' "$FORK_OUT/bin/hexciri-battery-low-dismiss" | grep -v '^.*# omarchy:' || true)"
[ -z "$_omarchy_left" ] || die "unexpected omarchy reference in hexciri-battery-low-dismiss: $_omarchy_left"
unset _omarchy_left
grep -q 'hexciri-cmd-present pw-play' "$FORK_OUT/config/hexciri/hooks/battery-low.d/play-warning-sound" || die "staged warning-sound hook lost hexciri-cmd-present pw-play"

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
# Wave 5 fix: push-files lands files/ payloads as 644 in git (exec bit
# lost), so the runner's mirror installs this bin non-executable; legacy
# install_new_file installed it 755. Restore the bit before the -x check
# below (deployment chmods bin/* +x anyway; this only matters at patch
# time). The other 7 files/bin/* payloads are 644 in git too, but nothing
# at patch time -x-checks or executes them.
chmod +x "$FORK_OUT/bin/hexciri-battery-low-dismiss"
[ -x "$FORK_OUT/bin/hexciri-battery-low-dismiss" ] || die "hexciri-battery-low-dismiss is not executable"
[ -f "$FORK_OUT/config/hexciri/hooks/battery-low.d/play-warning-sound" ] || die "staged play-warning-sound hook missing"


# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  battery persistent warnings: low-battery warnings stay visible + audible, dismissed on charge/recovery (PR #20286 reworked onto 92)"
