#!/bin/bash
# Focused fixture test for the boot splash's GPU ordering
# (unit 181 files/default/splash/session find_cards).
#
# Cases: hybrid laptop with NVIDIA disconnected, dokoz-style NVIDIA boot
# display + AMD iGPU both connected, NVIDIA-only, firmware-only, and a
# hybrid where NVIDIA is connected but is not the boot display.
#
# Run: bash v2/tests/find-cards-test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
session="$here/../units/181-boot-splash-dracut/files/default/splash/session"
[ -f "$session" ] || { echo "ERROR: $session not found" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
drm="$tmp/drm"
dri="$tmp/dri"
mkdir -p "$drm" "$dri"

# Extract the display helpers (brace counted) and point them at the fixture.
extract() {
  awk -v fn="$1" '
    $0 ~ "^" fn "\\(\\) \\{" { on = 1; depth = 0 }
    on {
      print
      depth += gsub(/\{/, "{") - gsub(/\}/, "}")
      if (depth == 0) exit
    }
  ' "$session"
}
{
  extract find_cards
  extract has_connectors
  extract has_connected_output
} | sed -e "s|/sys/class/drm|$drm|g" -e "s|/dev/dri|$dri|g" > "$tmp/functions.sh"
# shellcheck disable=SC1090
. "$tmp/functions.sh"

fail=0
card() { # name driver status [boot_vga]
  local name=$1 driver=$2 status=$3 boot=${4:-0} dir
  dir="$drm/$name"
  mkdir -p "$dir/device" "$drm/$name-1"
  printf '%s\n' "$status" > "$drm/$name-1/status"
  printf '%s\n' "$boot" > "$dir/device/boot_vga"
  ln -sfn "/drivers/$driver" "$dir/device/driver"
  : > "$dri/$name"
}
reset() { rm -rf "$drm" "$dri"; mkdir -p "$drm" "$dri"; }
expect() { # label expected_native expected_connected
  local label=$1 want_native=$2 want_connected=$3
  find_cards || true
  if [ "$native" != "$want_native" ] || [ "$native_connected" != "$want_connected" ]; then
    echo "FAIL: $label (native='$native' connected='$native_connected', want '$want_native'/'$want_connected')"
    fail=1
  else
    echo "ok: $label"
  fi
}

# 1. Hybrid laptop, nothing plugged into NVIDIA: use the connected AMD GPU.
reset
card card0 nvidia disconnected
card card1 amdgpu connected
expect "hybrid laptop skips disconnected NVIDIA" "$dri/card1" 1

# 2. dokoz: NVIDIA drives the main display (boot_vga) and the AMD iGPU has a
#    second display. NVIDIA must stay selected and come first.
reset
card card0 nvidia connected 1
card card1 amdgpu connected 0
expect "NVIDIA boot display is kept on a both-connected machine" "$dri/card0:$dri/card1" 1

# 3. NVIDIA is the only GPU.
reset
card card0 nvidia connected 1
expect "NVIDIA-only machine keeps NVIDIA" "$dri/card0" 1

# 4. Firmware framebuffer only: no native card, fallback preserved.
reset
card card0 simple-framebuffer connected
expect "firmware-only falls back to the firmware framebuffer" "" ""
[ "$firmware" = "$dri/card0" ] || { echo "FAIL: firmware='$firmware'"; fail=1; }

# 5. NVIDIA connected but not the boot display, AMD connected: hold NVIDIA.
reset
card card0 nvidia connected 0
card card1 amdgpu connected 0
expect "connected NVIDIA without boot display is held aside" "$dri/card1" 1

# 6. boot_vga breaks a tie between two connected non-NVIDIA GPUs.
reset
card card0 amdgpu connected 0
card card1 i915 connected 1
expect "boot_vga is first among connected displays" "$dri/card1:$dri/card0" 1

exit "$fail"
