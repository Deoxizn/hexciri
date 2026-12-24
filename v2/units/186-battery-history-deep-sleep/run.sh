#!/usr/bin/env bash
# Unit 186-battery-history-deep-sleep: Deep sleep wattage + Stand-by estimate,
# usage-history flush fix (upstream PR #22209).
#
# Battery history now shows Deep sleep wattage and a Stand-by (hours/days
# remaining) estimate; usage history persists on every 1% level change, hour
# rollover, or 5-minute interval instead of only on hour/source/screen changes,
# so a shell teardown on shutdown no longer drops up to an hour of charging or
# usage; hexciri-battery-status falls back to the persistent sleep-history.tsv
# (within 7 days) after a reboot clears /run/hexciri/last-sleep. The new
# bin/omarchy-battery-usage CLI is NOT ported (no entry-point wiring, no fork
# target); the PR's user-facing value is fully delivered by the 6 ported files.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-186}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying battery history: Deep sleep + Stand-by, usage flush fix (unit 186)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
grep -q 'sleep_state_dir=' "$FORK_OUT/bin/hexciri-battery-status" || die "battery-status lost sleep_state_dir"
grep -q 'read_sleep_fields' "$FORK_OUT/bin/hexciri-battery-status" || die "battery-status lost read_sleep_fields"
grep -q 'sleep-history.tsv' "$FORK_OUT/bin/hexciri-battery-status" || die "battery-status lost sleep-history.tsv fallback"
grep -q 'sleep_standby_hours' "$FORK_OUT/bin/hexciri-battery-status" || die "battery-status lost sleep_standby_hours"
grep -q 'power.deepSleep' "$FORK_OUT/default/i18n/en/shell.json" || die "shell.json lost power.deepSleep"
grep -q 'power.durationDays' "$FORK_OUT/default/i18n/en/shell.json" || die "shell.json lost power.durationDays"
grep -q 'power.durationDaysHours' "$FORK_OUT/default/i18n/en/shell.json" || die "shell.json lost power.durationDaysHours"
grep -q 'power.standby' "$FORK_OUT/default/i18n/en/shell.json" || die "shell.json lost power.standby"
if grep -q 'power.lastSleep' "$FORK_OUT/default/i18n/en/shell.json"; then
  die "removed power.lastSleep key survived in shell.json"
fi
grep -q 'formatStandbyRemaining' "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "Model.js lost formatStandbyRemaining"
grep -q 'standbyRemaining' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost standbyRemaining"
grep -q 'power.deepSleep' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost power.deepSleep"
grep -q 'power.standby' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost power.standby"
grep -q 'if (!root.batteryPresent) return Model.profileIcon(root.activeProfile)' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost batteryless profile icon"
grep -q 'onBatteryServiceChanged' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost battery service sync"
grep -q 'chargeLimitSupported: root.batteryPresent &&' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml charge limit lost batteryPresent gate"
grep -q '"hexciri-powerprofiles-set", "autodetect", profile' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost autodetect profile apply"
grep -q 'visible: root.batteryPresent' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml battery-only sections lost batteryPresent visibility"
grep -q 'component InfoPair: Item' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost InfoPair Item rework"
if grep -q 'power.lastSleep' "$FORK_OUT/shell/plugins/panels/power/Panel.qml"; then
  die "removed power.lastSleep reference survived in Panel.qml"
fi
grep -q 'shouldSaveUsage' "$FORK_OUT/shell/plugins/services/battery/BatteryModel.js" || die "BatteryModel.js lost shouldSaveUsage"
grep -q 'usageSavedAt' "$FORK_OUT/shell/plugins/services/battery/Service.qml" || die "battery Service.qml lost usageSavedAt"
grep -q 'shouldSaveUsage(usageSavedAt' "$FORK_OUT/shell/plugins/services/battery/Service.qml" || die "battery Service.qml lost shouldSaveUsage call"
if grep -q 'newHour' "$FORK_OUT/shell/plugins/services/battery/Service.qml"; then
  die "superseded newHour persist logic survived in battery Service.qml"
fi
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$FORK_OUT/default/i18n/en/shell.json" || die "shell.json does not parse after the i18n edit"
node --check "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "Model.js fails node --check"
node --check "$FORK_OUT/shell/plugins/services/battery/BatteryModel.js" || die "BatteryModel.js fails node --check"
bash -n "$FORK_OUT/bin/hexciri-battery-status" || die "battery-status fails bash -n"
info "  battery history: Deep sleep wattage + Stand-by estimate, usage persists on 1% change / 5-min intervals"
