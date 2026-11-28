#!/usr/bin/env bash
# Hexciri fork patch 90: enable intel-lpmd on Arrow Lake-U and Wildcat
# Lake Intel laptops (upstream PR #20397, Devi 2026-11-28 re-triage).
# Upstream: https://github.com/omacom/omarchy/pull/20397
# Verified against the PR's actual .diff (2026-11-28) and the live fork
# files: pin tarball 94a8c3c + install.sh rename map (no earlier patch
# touches lpmd.sh; the file is not in FORK_OUT at all, see below).
#
# What the PR has, and what the fork takes:
#   1. install/hardware/intel/lpmd.sh allowlist -> PORTED below:
#      CPU models 181 (Arrow Lake-U) and 213 (Wildcat Lake) join the
#      regex, and the comment lists them. Two lines, verbatim.
#   2. migrations/1795772620.sh -> PORTED below as a live
#      convergence step in THIS patch file (patch 72's pattern: the
#      fork has no migrations/ dir and no migrations runner, so the
#      patch itself is the migration equivalent). On an Intel laptop
#      with a battery and CPU model 181 or 213 it installs intel-lpmd
#      and enables the service; everything else exits 0. No-op on
#      re-runs once the service is enabled and active.
#   3. Nothing else in the PR.
#
# Fork landing problem (read before assuming this patch is dead
# weight): copy_subsets copies install/helpers only, never
# install/hardware, and bin/omarchy-apply-hardware (which runs
# install/hardware/all.sh, including lpmd.sh) is NOT in
# is_allowed_bin, so the fork installer never copies lpmd.sh and
# never runs it. intel-lpmd is never installed by Hexciri today, on
# any Intel laptop. This patch therefore does two things: it stages
# the (renamed, extended) lpmd.sh into FORK_OUT/install/hardware/
# from an embedded copy, so the fork finally carries the file and
# placement copies it to /usr/share/hexciri/install/hardware/ (the
# single source the migration step below and patch 94 both use), and
# it runs the migration convergence itself, which is what actually
# installs the daemon on an existing 181/213 laptop. The remaining
# gap is fresh installs: nothing invokes lpmd.sh at install time,
# so a new Arrow Lake-U / Wildcat Lake install still needs the
# migration step (which runs on the first hexciri update) or a
# future copy_subsets + install-time hardware step. That follow-up
# is install-wide, not this patch.
#
# Depends only on intel-lpmd package availability on Arch/EOS
# (extra repo). The package check is pacman -Q before installing;
# a missing package fails loudly in the migration step, never
# silently.
#
# Lands before patch 94: both touch lpmd.sh, and 94 sims against
# the tree with this patch applied.
#
# Standalone: bash v2/patches/90-lpmd-arrow-wildcat.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. HEXCIRI_CPUINFO_PATH and
#   HEXCIRI_POWER_SUPPLY_PATH override /proc/cpuinfo and
#   /sys/class/power_supply for the migration step (sims/tests only).
#   Idempotent: re-running on an already-patched tree prints
#   "already present, skipping" and changes nothing; the migration
#   step re-runs but converges to a no-op once the service is up. A
#   present lpmd.sh with different content dies rather than
#   clobbering it.
#
# Syntax check note: the staged lpmd.sh gets bash -n; the migration
# step is bash, so bash -n on this script covers it.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "90-lpmd-arrow-wildcat.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "90-lpmd-arrow-wildcat.sh: $1" >&2; exit 1; }
CHANGED=0

LPmd="$FORK_OUT/install/hardware/intel/lpmd.sh"

# --- 1. Stage install/hardware/intel/lpmd.sh with 181 + 213 ---
# copy_subsets never copies install/hardware, so the file is absent
# from FORK_OUT: create it from the embedded renamed copy (pin
# 94a8c3c + rename map + the PR's two-line extension). If a future
# copy_subsets change lands the file first, edit it in place instead.
step "Staging install/hardware/intel/lpmd.sh (Arrow Lake-U 181 + Wildcat Lake 213)"
if [ -f "$LPmd" ]; then
  if grep -q '181|183|186|189|191|204|213' "$LPmd" && grep -q 'Arrow Lake-U (181)' "$LPmd"; then
    printf 'install/hardware/intel/lpmd.sh Arrow Lake-U + Wildcat Lake already present, skipping\n' >>"$_patch_log"
  else
    _PY_OUT="$(mktemp)"
    python3 - "$LPmd" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 90 lpmd.sh edit failed"; }
import sys


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


path = sys.argv[1]
with open(path) as f:
    text = f.read()
old_comment = ('# Supported models: Alder Lake (151/154), Raptor Lake (183/186/191),\n'
               '# Meteor Lake (170/172), Lunar Lake (189), Panther Lake (204)\n')
new_comment = ('# Supported models: Alder Lake (151/154), Meteor Lake (170/172), Arrow Lake-U (181),\n'
               '# Raptor Lake (183/186/191), Lunar Lake (189), Panther Lake (204), Wildcat Lake (213)\n')
if text.count(old_comment) != 1:
    _die('lpmd.sh comment anchor occurs %d times, want exactly 1' % text.count(old_comment))
text = text.replace(old_comment, new_comment, 1)
old_re = 'if [[ "$cpu_model" =~ ^(151|154|170|172|183|186|189|191|204)$ ]]; then'
new_re = 'if [[ $cpu_model =~ ^(151|154|170|172|181|183|186|189|191|204|213)$ ]]; then'
if text.count(old_re) != 1:
    _die('lpmd.sh allowlist anchor occurs %d times, want exactly 1' % text.count(old_re))
text = text.replace(old_re, new_re, 1)
if text.count('181|183|186|189|191|204|213') != 1 or text.count('Arrow Lake-U (181)') != 1:
    _die('patched lpmd.sh lacks the 181/213 extension exactly once')
if 'omarchy-' in text or 'OMARCHY_' in text:
    _die('patched lpmd.sh still carries an upstream omarchy name')
with open(path, "w") as f:
    f.write(text)
print("patched: install/hardware/intel/lpmd.sh Arrow Lake-U + Wildcat Lake allowlist added")
PY
    cat "$_PY_OUT" >>"$_patch_log"
    _PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
    CHANGED=$((CHANGED + _PY_EDITS))
    rm -f "$_PY_OUT"
  fi
else
  mkdir -p "$(dirname "$LPmd")"
  cat >"$LPmd" <<'LPMD_EOF'
# Install Intel Low Power Mode Daemon for supported hybrid Intel CPUs (Alder Lake and newer)
# Supported models: Alder Lake (151/154), Meteor Lake (170/172), Arrow Lake-U (181),
# Raptor Lake (183/186/191), Lunar Lake (189), Panther Lake (204), Wildcat Lake (213)

if hexciri-hw-intel && hexciri-battery-present; then
  cpu_model=$(grep -m1 "^model\s*:" /proc/cpuinfo 2>/dev/null | cut -d: -f2 | tr -d ' ')
  if [[ $cpu_model =~ ^(151|154|170|172|181|183|186|189|191|204|213)$ ]]; then
    if [[ -n ${HEXCIRI_PKG_QUEUE_FILE:-} && -n ${HEXCIRI_SERVICE_QUEUE_FILE:-} ]]; then
      HEXCIRI_PKG_DEFER=1 hexciri-pkg-add intel-lpmd
      printf '%s\n' intel_lpmd.service >>"$HEXCIRI_SERVICE_QUEUE_FILE"
    else
      hexciri-pkg-add intel-lpmd
      sudo systemctl enable intel_lpmd.service
    fi
  fi
fi
LPMD_EOF
  chmod +x "$LPmd"
  printf 'patched: install/hardware/intel/lpmd.sh staged (Arrow Lake-U + Wildcat Lake allowlist)\n' >>"$_patch_log"
  CHANGED=$((CHANGED + 1))
fi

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
  printf 'lpmd arrow/wildcat patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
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

printf 'lpmd arrow/wildcat patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 90: intel-lpmd enabled for Arrow Lake-U (181) + Wildcat Lake (213) (PR #20397)"
