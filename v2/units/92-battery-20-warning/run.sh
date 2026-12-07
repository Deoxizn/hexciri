#!/usr/bin/env bash
# Unit 92-battery-20-warning: Low-battery warning at 20% as well as 10% (upstream PR #20264). (legacy patch 92).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-92}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
_BATTERY_MODEL="$FORK_OUT/shell/plugins/services/battery/BatteryModel.js"
_BATTERY_SERVICE="$FORK_OUT/shell/plugins/services/battery/Service.qml"
[ -f "$_BATTERY_MODEL" ] || die "BatteryModel.js not found in fork output: $_BATTERY_MODEL"
[ -f "$_BATTERY_SERVICE" ] || die "battery Service.qml not found in fork output: $_BATTERY_SERVICE"
# Patch 55's battery edits must already be in the tree: 92's anchors key
# on its chargeLimitProcess / WatchedFile neighbours.
grep -q 'chargeLimitProcess' "$_BATTERY_SERVICE" || die "patch 55 battery service edits not present in Service.qml (chargeLimitProcess missing)"
grep -q 'shouldRearmChargeLimit' "$_BATTERY_MODEL" || die "patch 55 battery model edits not present in BatteryModel.js (shouldRearmChargeLimit missing)"


CHANGED=0
step "Applying Low-battery warning at 20% as well as 10% (unit 92)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
node --check "$_BATTERY_MODEL" || die "node --check failed on shell/plugins/services/battery/BatteryModel.js"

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

info "  battery 20% warning: low-battery warning at 20% as well as 10% (PR #20264; one warning per threshold per discharge)"
