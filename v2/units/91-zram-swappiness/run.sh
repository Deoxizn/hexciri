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


# Focused RAM-tier test: <=8 GiB scales the desktop's MemoryMin floors to
# 12.5%, 32 GiB removes them again (#23174).
_tmp=$(mktemp -d)
trap 'rm -rf "$_tmp"' EXIT
printf 'MemTotal: 8000000 kB\n' >"$_tmp/meminfo"
HEXCIRI_MEMINFO="$_tmp/meminfo" HEXCIRI_SYSCTL_DIR="$_tmp/sysctl" HEXCIRI_ZRAM_DIR="$_tmp/zram" \
  HEXCIRI_SYSTEMD_DIR="$_tmp/systemd" HEXCIRI_ZRAM_GENERATOR=/bin/true \
  bash "$FORK_OUT/install/hardware/low-memory.sh"
grep -Fqx 'MemoryMin=12.5%' "$_tmp/systemd/system/user.slice.d/zz-hexciri-low-memory.conf" || die "8 GiB did not scale user.slice MemoryMin"
grep -Fqx '[Service]' "$_tmp/systemd/system/user@.service.d/zz-hexciri-low-memory.conf" || die "user@.service floor is not a Service section"
grep -Fqx '[Slice]' "$_tmp/systemd/user/session.slice.d/zz-hexciri-low-memory.conf" || die "session.slice floor is not a Slice section"
printf 'MemTotal: 16000000 kB\n' >"$_tmp/meminfo"
HEXCIRI_MEMINFO="$_tmp/meminfo" HEXCIRI_SYSCTL_DIR="$_tmp/sysctl" HEXCIRI_ZRAM_DIR="$_tmp/zram" \
  HEXCIRI_SYSTEMD_DIR="$_tmp/systemd" HEXCIRI_ZRAM_GENERATOR=/bin/true \
  bash "$FORK_OUT/install/hardware/low-memory.sh"
[ -e "$_tmp/zram/95-hexciri-low-memory.conf" ] || die "16 GiB did not get the compressed-swap profile"
[ ! -e "$_tmp/sysctl/99-hexciri-watermark.conf" ] || die "16 GiB wrote a watermark override"
printf 'MemTotal: 32000000 kB\n' >"$_tmp/meminfo"
HEXCIRI_MEMINFO="$_tmp/meminfo" HEXCIRI_SYSCTL_DIR="$_tmp/sysctl" HEXCIRI_ZRAM_DIR="$_tmp/zram" \
  HEXCIRI_SYSTEMD_DIR="$_tmp/systemd" HEXCIRI_ZRAM_GENERATOR=/bin/true \
  bash "$FORK_OUT/install/hardware/low-memory.sh"
[ ! -e "$_tmp/systemd/system/user.slice.d/zz-hexciri-low-memory.conf" ] || die "32 GiB kept the scaled MemoryMin floor"
[ ! -e "$_tmp/zram/95-hexciri-low-memory.conf" ] || die "32 GiB kept the compressed-swap profile"
grep -Fqx 'vm.watermark_scale_factor=50' "$_tmp/sysctl/99-hexciri-watermark.conf" || die "32 GiB did not scale the watermark to 50"
rm -rf "$_tmp"

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  patch 91: low-memory zram + swappiness=100 (PR #20420; staged confs + script, placement step extended)"
