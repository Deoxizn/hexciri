#!/usr/bin/env bash
# Unit 205-yoga-n1x-power: lift the boot-time power limit on AC on the Lenovo
# Yoga Pro 9 15N1X11 (upstream PR #23418).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-205}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying Yoga Pro 9 N1X boot power limit fix (unit 205)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  rm -f "$_PY_OUT"
done
unset _b

bash -n "$FORK_OUT/bin/hexciri-apply-yoga-pro9-n1x-power" || die "bash -n failed on the Yoga power helper"
grep -q 'ExecStart=/usr/share/hexciri/bin/hexciri-apply-yoga-pro9-n1x-power' \
  "$FORK_OUT/etc/systemd/system/hexciri-yoga-pro9-n1x-power.service" ||
  die "Yoga power service lost its ExecStart"

# Fixture: only the connector with an online charger is reset. The real UCSI
# and power-supply trees are never touched.
_fixture=$(mktemp -d)
trap 'rm -rf "$_fixture"' EXIT
mkdir -p "$_fixture/ucsi/USBC000:00" "$_fixture/psy/ucsi-source-psy-USBC000:001" "$_fixture/psy/ucsi-source-psy-USBC000:002"
: >"$_fixture/ucsi/USBC000:00/command"
echo 0 >"$_fixture/psy/ucsi-source-psy-USBC000:001/online"
echo 1 >"$_fixture/psy/ucsi-source-psy-USBC000:002/online"
HEXCIRI_YOGA_PRO9_N1X_UCSI_DIR="$_fixture/ucsi" \
  HEXCIRI_YOGA_PRO9_N1X_POWER_SUPPLY_DIR="$_fixture/psy" \
  HEXCIRI_YOGA_PRO9_N1X_WAIT_SECONDS=0 \
  bash "$FORK_OUT/bin/hexciri-apply-yoga-pro9-n1x-power" >/dev/null
[[ $(<"$_fixture/ucsi/USBC000:00/command") == "0x820003" ]] ||
  die "Yoga power helper did not reset the charger's connector"
: >"$_fixture/ucsi/USBC000:00/command"
echo 0 >"$_fixture/psy/ucsi-source-psy-USBC000:002/online"
HEXCIRI_YOGA_PRO9_N1X_UCSI_DIR="$_fixture/ucsi" \
  HEXCIRI_YOGA_PRO9_N1X_POWER_SUPPLY_DIR="$_fixture/psy" \
  HEXCIRI_YOGA_PRO9_N1X_WAIT_SECONDS=0 \
  bash "$FORK_OUT/bin/hexciri-apply-yoga-pro9-n1x-power" >/dev/null
[[ ! -s "$_fixture/ucsi/USBC000:00/command" ]] || die "Yoga power helper wrote a reset on battery"

# Enable only on the machine this is for; everywhere else the unit is inert.
if grep -qi "Yoga Pro 9 15N1X11" /sys/class/dmi/id/product_name 2>/dev/null; then
  sudo systemctl enable hexciri-yoga-pro9-n1x-power.service || true
fi

info "  patch 205: Yoga Pro 9 N1X boot power limit on AC (PR #23418)"
