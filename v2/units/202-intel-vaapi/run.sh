#!/usr/bin/env bash
# Unit 202-intel-vaapi: install the generation-correct Intel VAAPI driver(s),
# from sysfs PCI IDs (upstream #8514, 2026-12-11).
#
# New hardware-support machinery, not a fix to an existing unit: 100-144 is
# the Nvidia hybrid lib32 stack and 66-chromium-vaapi is browser flags, so
# neither owns Intel driver installation. Fresh installs and existing installs
# both run this unit (the units runner treats a new MANIFEST entry as pending).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-202}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

HELPER="$FORK_OUT/bin/hexciri-hw-intel-vaapi-driver"

step "Installing the generation-correct Intel VAAPI driver (unit 202)"
[ -f "$HELPER" ] || unit_die "$UNIT_ID" "$HELPER is missing from the fork"
chmod +x "$HELPER"
bash -n "$HELPER" || unit_die "$UNIT_ID" "bash -n failed on $HELPER"

# One driver package per line; the helper exits 1 when no supported Intel GPU.
drivers=()
while IFS= read -r _line; do
  [ -n "$_line" ] && drivers+=("$_line")
done < <(HEXCIRI_PCI_DEVICES_PATH="${HEXCIRI_PCI_DEVICES_PATH:-/sys/bus/pci/devices}" bash "$HELPER" || true)
unset _line

if [ "${#drivers[@]}" -eq 0 ]; then
  info "  Intel VAAPI: no supported Intel display device, nothing to install"
  exit 0
fi

# iHD needs the VPL runtime; i965 is the older driver. A hybrid Intel machine
# can need both, so collect and deduplicate rather than picking one.
_packages=()
for _driver in "${drivers[@]}"; do
  case "$_driver" in
    intel-media-driver) _packages+=(intel-media-driver libvpl vpl-gpu-rt) ;;
    libva-intel-driver) _packages+=(libva-intel-driver) ;;
    *) unit_die "$UNIT_ID" "unknown Intel VAAPI driver from the helper: $_driver" ;;
  esac
done
unset _driver

_packages_unique=()
declare -A _seen=()
for _pkg in "${_packages[@]}"; do
  [ -n "${_seen[$_pkg]:-}" ] && continue
  _seen[$_pkg]=1
  _packages_unique+=("$_pkg")
done
unset _pkg _seen _packages

_missing=()
for _pkg in "${_packages_unique[@]}"; do
  if hexciri-pkg-missing "$_pkg"; then _missing+=("$_pkg"); fi
done
unset _pkg

if [ "${#_missing[@]}" -eq 0 ]; then
  info "  Intel VAAPI: ${_packages_unique[*]} already installed"
  exit 0
fi

info "  Intel VAAPI: detected ${drivers[*]}, installing ${_missing[*]}"
# Existing hardware-package pattern: a failed install is loud and retried on
# the next update. Never uninstall the other Intel driver here; a second GPU
# may need it, and removing user packages during an update is out of scope.
hexciri-pkg-add "${_missing[@]}" ||
  unit_die "$UNIT_ID" "could not install Intel VAAPI packages (${_missing[*]}); hardware video acceleration is NOT installed. Fix pacman, then retry: hexciri update"

_still_missing=()
for _pkg in "${_missing[@]}"; do
  if hexciri-pkg-missing "$_pkg"; then _still_missing+=("$_pkg"); fi
done
unset _pkg
[ "${#_still_missing[@]}" -eq 0 ] ||
  unit_die "$UNIT_ID" "Intel VAAPI packages still missing after install: ${_still_missing[*]}. Retry: hexciri update"

info "  Intel VAAPI: installed ${_missing[*]}"
