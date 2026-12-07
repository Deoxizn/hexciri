#!/usr/bin/env bash
# Unit 41-network-bluetooth-clis: Network Wi-Fi/Ethernet + Bluetooth CLIs (upstream PRs #20331/#20332). (legacy patch 41).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-41}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
export PY_COUNT_FILE="$(mktemp)"
CHANGED=0
step "Applying Network Wi-Fi/Ethernet + Bluetooth CLIs (unit 41)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
rm -f "$PY_COUNT_FILE"
python3 - "$FORK_OUT" <<'PY' || die "python parse check failed on the new network/bluetooth CLIs"
import sys
for rel in ["bin/hexciri-network-ethernet", "bin/hexciri-network-wifi", "bin/hexciri-bluetooth"]:
    p = sys.argv[1] + "/" + rel
    compile(open(p, encoding="utf-8").read(), p, "exec")
print("python parse check ok: hexciri-network-ethernet, hexciri-network-wifi, hexciri-bluetooth")
PY
bash -n "$FORK_OUT/bin/hexciri" || die "bash -n failed on patched bin/hexciri"

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  network-bluetooth-clis: hexciri network wifi/ethernet + hexciri bluetooth CLIs installed (PRs #20331/#20332)"
