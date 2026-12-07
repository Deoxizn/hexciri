#!/usr/bin/env bash
# Unit 55-power-panel: Power panel: sleep drain, battery health, 80% charge limit (upstream PR #20379). (legacy patch 55).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-55}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Power panel: sleep drain, battery health, 80% charge limit (unit 55)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
bash -n "$FORK_OUT/bin/hexciri-battery-limit" || die "bash -n failed on bin/hexciri-battery-limit"
grep -q 'HEXCIRI_' "$FORK_OUT/bin/hexciri-battery-limit" || die "bin/hexciri-battery-limit lost its HEXCIRI_ env vars"

bash -n "$FORK_OUT/default/systemd/system-sleep/hexciri-sleep-stats" || die "bash -n failed on default/systemd/system-sleep/hexciri-sleep-stats"
grep -q 'HEXCIRI_' "$FORK_OUT/default/systemd/system-sleep/hexciri-sleep-stats" || die "default/systemd/system-sleep/hexciri-sleep-stats lost its HEXCIRI_ env vars"

node --check "$FORK_OUT/shell/plugins/services/battery/BatteryModel.js" || die "node --check failed on shell/plugins/services/battery/BatteryModel.js"

node --check "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "node --check failed on shell/plugins/panels/power/Model.js"

python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$FORK_OUT/default/i18n/en/shell.json" || die "JSON invalid after edit: default/i18n/en/shell.json"


# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  power panel: sleep drain, battery health, 80% charge limit (PR #20379)"
