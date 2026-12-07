#!/usr/bin/env bash
# Unit 151-battery-history: Battery bar + power panel history: 24h chart, screen-on tally, battery saver (upstream #20799/#20820/#20881). (legacy patch 151).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-151}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Battery bar + power panel history: 24h chart, screen-on tally, battery saver (unit 151)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
grep -q 'paintedContentWidth' "$FORK_OUT/shell/Ui/BarIconButton.qml" || die "BarIconButton lost paintedContentWidth"
grep -q 'labelInset' "$FORK_OUT/shell/Ui/BarIconButton.qml" || die "BarIconButton lost labelInset"
if grep -q 'labelMetrics' "$FORK_OUT/shell/Ui/BarIconButton.qml"; then
  die "BarIconButton still references labelMetrics"
fi
grep -q 'usageChart' "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "Model.js lost usageChart"
grep -q 'chargeLimitLabel' "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "Model.js lost chargeLimitLabel"
if grep -q 'chargeLimitHeader' "$FORK_OUT/shell/plugins/panels/power/Model.js" "$FORK_OUT/shell/plugins/panels/power/Panel.qml"; then
  die "chargeLimitHeader survived the rename to chargeLimitLabel"
fi
grep -q 'recordUsage' "$FORK_OUT/shell/plugins/services/battery/BatteryModel.js" || die "BatteryModel.js lost recordUsage"
grep -q 'function screen(state' "$FORK_OUT/shell/plugins/services/battery/Service.qml" || die "battery Service.qml lost the screen IPC"
grep -q 'hexciri-shell -q battery screen off' "$FORK_OUT/bin/hexciri-brightness-display" || die "brightness-display lost the screen-off report"
grep -q 'hexciri-shell -q battery screen on' "$FORK_OUT/bin/hexciri-brightness-display" || die "brightness-display lost the screen-on report"
grep -q 'power.batteryHistory' "$FORK_OUT/default/i18n/en/shell.json" || die "shell.json lost power.batteryHistory"
if grep -q 'power.chargeCycles\|power.toppingUpNext\|power.toppingUpOnce\|power.chargeLimitSection' "$FORK_OUT/default/i18n/en/shell.json"; then
  die "removed power i18n keys survived"
fi
grep -q 'power.batteryHistory' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost the usage-history section"
node --check "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "Model.js fails node --check"
node --check "$FORK_OUT/shell/plugins/services/battery/BatteryModel.js" || die "BatteryModel.js fails node --check"
bash -n "$FORK_OUT/bin/hexciri-brightness-display" || die "brightness-display fails bash -n"
info "  battery history: battery bar + power panel history (24h chart, screen-on tally, battery saver; manual/tests skipped)"
