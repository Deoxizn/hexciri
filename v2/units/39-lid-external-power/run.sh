#!/usr/bin/env bash
# Unit 39-lid-external-power: lid policy and the lid-on-ac command.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-39}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying lid-on-AC policy (unit 39)"
bash -n "$FORK_OUT/bin/hexciri-system-lid-on-ac" || die "bash -n failed on hexciri-system-lid-on-ac"
grep -q 'HandleLidSwitchExternalPower=suspend' "$FORK_OUT/bin/hexciri-system-lid-on-ac" ||
  die "hexciri-system-lid-on-ac lost the suspend override"
grep -q '40-hexciri-lid-on-ac.conf' "$FORK_OUT/bin/hexciri-system-lid-on-ac" ||
  die "hexciri-system-lid-on-ac lost its drop-in name"
info "  patch 39: lid-on-AC suspend override command (PR #22986)"
