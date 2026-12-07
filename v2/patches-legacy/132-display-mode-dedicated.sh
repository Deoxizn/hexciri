#!/usr/bin/env bash
# Hexciri fork patch 132: display-mode toggle handles Dedicated mode.
#
# The gap (patch 82's known pre-existing gap, 2026-11-28): patch 82
# flipped the Hardware menu guards so any non-Integrated mode (Hybrid,
# Dedicated, ...) shows "Switch to iGPU", but the fork's
# hexciri-device-gpu-hybrid toggle only handles Integrated <-> Hybrid
# and errors ("Hybrid GPU not found or in unknown mode", exit 1) on
# any other mode. In Dedicated mode the menu offers a switch the
# toggle cannot perform.
#
# The fix: share the Hybrid -> Integrated case with Dedicated.
# Dedicated -> Integrated needs exactly the Hybrid -> Integrated
# steps (install the supergfxd startup-delay override, install the
# force-igpu system-sleep hook, rewrite the config to Integrated +
# vfio_enable true, reboot), because those steps prepare the machine
# for booting in Integrated mode, regardless of which mode it came
# from. The confirm prompt (gpu.useIntegrated, "Use only integrated
# GPU and reboot?") is the same for both. Other modes (Vfio,
# AsusEgpu, AsusMuxDgpu, unknown) still hit the *) error, which is
# correct: they have different semantics and must not silently switch
# to Integrated.
#
# Both menu rows ("Switch to dGPU" and "Switch to iGPU") call this
# same toggle, which dispatches on the current mode, so this one
# change fixes the Dedicated-mode row with no menu or i18n change.
#
# Standalone: bash v2/patches/132-display-mode-dedicated.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A missing file or anchor dies loudly, so a real
#   upstream drift fails loud instead of shipping unpatched.
#
# Sim: parked-items-work/sim-132.py replays this patch onto a mock
# FORK_OUT carrying the live renamed toggle and checks: bash -n
# clean, idempotent second run, the Dedicated case is present and
# shares the Hybrid -> Integrated body, the *) error still catches
# other modes, and the case dispatches correctly against fake
# supergfxctl outputs (Integrated -> Hybrid, Hybrid -> Integrated,
# Dedicated -> Integrated, Vfio -> error).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "132-display-mode-dedicated.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "132-display-mode-dedicated.sh: $1" >&2; exit 1; }
CHANGED=0

# --- bin/hexciri-device-gpu-hybrid: Dedicated shares the Hybrid -> Integrated case ---
step "Extending the display-mode toggle to Dedicated mode (patch 132)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 132 toggle edit failed"; }
import sys

root = sys.argv[1]
rel = "bin/hexciri-device-gpu-hybrid"
fp = root + "/" + rel


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot extend the display-mode toggle" % rel)

MARKER = "# Patch 132: Dedicated mode also switches to iGPU"
if MARKER in s:
    print("display-mode toggle Dedicated case: already present, skipping")
    sys.exit(0)

OLD = '''"Hybrid")
  if gum confirm --affirmative "$(hexciri-i18n common.yes)" --negative "$(hexciri-i18n common.no)" "$(hexciri-i18n gpu.useIntegrated)"; then'''
NEW = '''# Patch 132: Dedicated mode also switches to iGPU. Patch 82's
# menu guards show "Switch to iGPU" in any non-Integrated mode, but
# this toggle only handled Integrated <-> Hybrid and errored on
# Dedicated. Dedicated -> Integrated needs exactly the Hybrid ->
# Integrated steps below (delay-start override, force-igpu sleep
# hook, config rewrite to Integrated, reboot), so share the case.
# Other modes (Vfio, eGPU, MuxDgpu) still hit the *) error.
"Hybrid"|"Dedicated")
  if gum confirm --affirmative "$(hexciri-i18n common.yes)" --negative "$(hexciri-i18n common.no)" "$(hexciri-i18n gpu.useIntegrated)"; then'''
if s.count(OLD) != 1:
    _die("anchor not found exactly once in %s (count %d): Hybrid -> Integrated case" % (rel, s.count(OLD)))
s = s.replace(OLD, NEW, 1)
with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: display-mode toggle Dedicated case shares the Hybrid -> Integrated body")
PY
cat "$_PY_OUT" >>"$_patch_log"
CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
rm -f "$_PY_OUT"

# --- Validation: patched toggle must still parse, Dedicated handled, *) intact ---
bash -n "$FORK_OUT/bin/hexciri-device-gpu-hybrid" || die "bash -n failed on patched hexciri-device-gpu-hybrid"
grep -Fq '"Hybrid"|"Dedicated")' "$FORK_OUT/bin/hexciri-device-gpu-hybrid" || die "toggle lost the Dedicated case"
grep -Fq '# Patch 132: Dedicated mode also switches to iGPU' "$FORK_OUT/bin/hexciri-device-gpu-hybrid" || die "toggle lost the patch 132 marker"
grep -Fq 'echo "Hybrid GPU not found or in unknown mode."' "$FORK_OUT/bin/hexciri-device-gpu-hybrid" || die "toggle lost the unknown-mode error"
[ "$(grep -Fc '"Hybrid")' "$FORK_OUT/bin/hexciri-device-gpu-hybrid")" = "0" ] || die "toggle still carries a bare Hybrid-only case"

printf 'display-mode-dedicated patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 132: display-mode toggle now handles Dedicated mode (Switch to iGPU works from Dedicated)"
