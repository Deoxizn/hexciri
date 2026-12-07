#!/usr/bin/env bash
# Unit 91-zram-swappiness: Low-memory zram + swappiness=100 for <=8 GiB machines (upstream PR #20420). (legacy patch 91).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-91}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Low-memory zram + swappiness=100 for <=8 GiB machines (unit 91)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
bash -n "$FORK_OUT/install/hardware/low-memory.sh" || die "bash -n failed on staged low-memory.sh"
grep -q '^zram-size = ram$' "$FORK_OUT/etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" || die "staged zram conf lost zram-size = ram"
grep -q '^compression-algorithm = zstd$' "$FORK_OUT/etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" || die "staged zram conf lost compression-algorithm = zstd"
grep -q '^vm.swappiness=100$' "$FORK_OUT/etc/sysctl.d/zz-hexciri-low-memory.conf" || die "staged sysctl conf lost vm.swappiness=100"


# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  patch 91: low-memory zram + swappiness=100 (PR #20420; staged confs + script, placement step extended)"
