#!/usr/bin/env bash
# Unit 90-lpmd-arrow-wildcat: intel-lpmd for Arrow Lake-U (181) + Wildcat Lake (213). (legacy patch 90).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-90}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
LPmd="$FORK_OUT/install/hardware/intel/lpmd.sh"

bash -n "$LPmd" || die "bash -n failed on install/hardware/intel/lpmd.sh"
grep -q '181|183|186|189|191|204|213' "$LPmd" || die "staged lpmd.sh lacks the 181/213 allowlist"
grep -q 'Arrow Lake-U (181)' "$LPmd" || die "staged lpmd.sh lacks the Arrow Lake-U comment"
grep -q 'Wildcat Lake (213)' "$LPmd" || die "staged lpmd.sh lacks the Wildcat Lake comment"
if grep -q 'omarchy-' "$LPmd" || grep -q 'OMARCHY_' "$LPmd"; then
  die "staged lpmd.sh still carries an upstream omarchy name"
fi


# --- 2. Migration equivalent (upstream migrations/1795772620.sh) ---
# Install and enable intel-lpmd on Arrow Lake-U and Wildcat Lake
# Intel laptops. Battery-gated, model-gated, idempotent: a machine
# that is not Intel, has no battery, or is not model 181/213 exits
# 0 here, and a machine where the service is already enabled and
# active does nothing on re-runs.
step "Enabling intel-lpmd on Arrow Lake-U / Wildcat Lake laptops (migration equivalent)"
if ! command -v systemctl >/dev/null 2>&1; then
  printf 'lpmd migration: no systemctl on PATH, skipping (no live system to converge)\n' >>"$_patch_log"
  info "  patch 90: intel-lpmd migration skipped (no systemctl here)"
else
  _CPUINFO="${HEXCIRI_CPUINFO_PATH:-/proc/cpuinfo}"
  _POWER_SUPPLY="${HEXCIRI_POWER_SUPPLY_PATH:-/sys/class/power_supply}"
  _IS_INTEL=0
  if command -v hexciri-hw-intel >/dev/null 2>&1; then
    hexciri-hw-intel && _IS_INTEL=1
  elif [ -r "$_CPUINFO" ] && [ "$(grep -m1 '^vendor_id' "$_CPUINFO" 2>/dev/null | cut -d: -f2 | tr -d ' ')" = "GenuineIntel" ]; then
    _IS_INTEL=1
  fi
  _HAS_BATTERY=0
  if command -v hexciri-battery-present >/dev/null 2>&1 && [ -z "${HEXCIRI_POWER_SUPPLY_PATH:-}" ] && [ -z "${HEXCIRI_CPUINFO_PATH:-}" ]; then
    hexciri-battery-present && _HAS_BATTERY=1
  else
    for _bat in "$_POWER_SUPPLY"/*; do
      [ -r "$_bat/present" ] && [ "$(cat "$_bat/present" 2>/dev/null)" = "1" ] || continue
      [ -r "$_bat/type" ] && [ "$(cat "$_bat/type" 2>/dev/null)" = "Battery" ] || continue
      [ -r "$_bat/scope" ] && [ "$(cat "$_bat/scope" 2>/dev/null)" = "Device" ] && continue
      _HAS_BATTERY=1
      break
    done
    unset _bat
  fi
  _CPU_MODEL="$(grep -m1 '^model\s*:' "$_CPUINFO" 2>/dev/null | cut -d: -f2 | tr -d ' ')"
  if [ "$_IS_INTEL" != "1" ] || [ "$_HAS_BATTERY" != "1" ]; then
    printf 'lpmd migration: not an Intel laptop with a battery (intel=%s battery=%s), skipping\n' "$_IS_INTEL" "$_HAS_BATTERY" >>"$_patch_log"
  elif [ "$_CPU_MODEL" != "181" ] && [ "$_CPU_MODEL" != "213" ]; then
    printf 'lpmd migration: CPU model %s is not Arrow Lake-U (181) or Wildcat Lake (213), skipping\n' "${_CPU_MODEL:-unknown}" >>"$_patch_log"
  else
    if command -v hexciri-pkg-add >/dev/null 2>&1; then
      hexciri-pkg-add intel-lpmd || die "hexciri-pkg-add intel-lpmd failed"
    elif command -v pacman >/dev/null 2>&1; then
      if ! pacman -Q intel-lpmd >/dev/null 2>&1; then
        sudo pacman -S --noconfirm --needed intel-lpmd || die "pacman -S intel-lpmd failed"
      fi
    else
      warn "no hexciri-pkg-add or pacman on PATH, cannot install intel-lpmd (run by hand: pacman -S intel-lpmd)"
    fi
    if ! systemctl is-enabled --quiet intel_lpmd.service 2>/dev/null ||
      ! systemctl is-active --quiet intel_lpmd.service 2>/dev/null; then
      sudo systemctl enable --now intel_lpmd.service || die "systemctl enable --now intel_lpmd.service failed"
      printf 'patched: intel-lpmd installed and enabled (CPU model %s)\n' "$_CPU_MODEL" >>"$_patch_log"
      CHANGED=$((CHANGED + 1))
    else
      printf 'lpmd migration: intel_lpmd.service already enabled and active, nothing to do\n' >>"$_patch_log"
    fi
  fi
  unset _CPUINFO _POWER_SUPPLY _IS_INTEL _HAS_BATTERY _CPU_MODEL
fi

info "  patch 90: intel-lpmd enabled for Arrow Lake-U (181) + Wildcat Lake (213) (PR #20397)"
