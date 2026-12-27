#!/usr/bin/env bash
# Live visual legacy/test theme check for #8720 session 3 consumers.
# Runs a real Quickshell fixture on a headless sway compositor, screenshots
# CornerRectangle/BorderSurface/SurfaceShadow in legacy defaults and in a
# test theme (gradient fills, shadow, rounding power), and checks the pixels.
# Skips cleanly when sway/grim/magick/quickshell are unavailable.
set -euo pipefail

FORK_OUT="${1:?usage: theme-consumers-visual-test.sh <FORK_OUT> [timeout]}"
TIMEOUT="${2:-6}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
for c in sway grim magick quickshell; do
  if ! command -v "$c" >/dev/null 2>&1; then
    echo "visual test skipped (missing $c)"
    exit 0
  fi
done

TMP="$(mktemp -d)"
SWAY_PID=""
QPID=""
cleanup() {
  [ -n "$QPID" ] && { kill "$QPID" 2>/dev/null || true; wait "$QPID" 2>/dev/null || true; }
  [ -n "$SWAY_PID" ] && { kill "$SWAY_PID" 2>/dev/null || true; wait "$SWAY_PID" 2>/dev/null || true; }
  rm -rf "$TMP"
}
trap cleanup EXIT

XDG="$TMP/xdg"; mkdir -p "$XDG"; chmod 700 "$XDG"
cat > "$TMP/sway.conf" <<'EOF'
output HEADLESS-1 resolution 640x360 bg #000000 solid_color
EOF
WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 \
  XDG_RUNTIME_DIR="$XDG" sway -c "$TMP/sway.conf" > "$TMP/sway.log" 2>&1 &
SWAY_PID=$!
for _ in $(seq 1 80); do
  [ -S "$XDG/wayland-1" ] && break
  sleep 0.05
done
[ -S "$XDG/wayland-1" ] || { tail -20 "$TMP/sway.log" >&2; echo "FAIL: headless sway did not start"; exit 1; }

CFG="$TMP/cfg"; mkdir -p "$CFG"
ln -s "$FORK_OUT/shell/Commons" "$CFG/Commons"
ln -s "$FORK_OUT/shell/Ui" "$CFG/Ui"
cat > "$CFG/shell.qml" <<'EOF'
import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

ShellRoot {
  readonly property var colorApi: Commons.Color
  PanelWindow {
    id: win
    anchors { top: true; left: true; right: false; bottom: false }
    implicitWidth: 420
    implicitHeight: 200
    color: "transparent"

    Rectangle { anchors.fill: parent; color: "#f0f0f0" }

    CornerRectangle {
      id: card
      x: 20; y: 30; width: 120; height: 100
      radius: 18
      roundingPower: Style.cornerRoundingPower
      color: Commons.Color.popups.background
      fillGradient: Commons.Color.popups.backgroundGradient
      border.color: "#000000"
      border.width: 1
    }

    BorderSurface {
      id: surface
      x: 240; y: 40; width: 120; height: 90
      radius: 18
      color: Commons.Color.menu.background
      fillGradient: Commons.Color.menu.backgroundGradient
      shadowSection: "popups"
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, 1)
    }

    Component.onCompleted: {
      colorApi.loadColors('background = "#1a1b26"\nforeground = "#c0caf5"\naccent = "#7aa2f7"\nred = "#f7768e"\nyellow = "#e0af68"\ncolor0 = "#1a1b26"\ncolor7 = "#c0caf5"\ncolor4 = "#7aa2f7"\n')
      if (Quickshell.env("VISUAL_TEST") === "test") {
        colorApi.loadShell("[popups]\nbackground = \"#112233 #445566 45deg\"\nbackground-alpha = 1.0\nborder = \"#ff0000\"\nborder-alpha = 1.0\nshadow-color = \"#000000\"\nshadow-alpha = 0.6\nshadow-blur = 8\nshadow-offset-y = 4\n\n[menu]\nbackground = \"#223344 #556677 30deg\"\nbackground-alpha = 1.0\nselected-background = \"#ff0000 #00ff00 0deg\"\n")
        Style.cornerRoundingPower = 1.5
        console.log("VISUAL_TEST_READY")
      } else {
        console.log("VISUAL_LEGACY_READY")
      }
    }
  }
}
EOF

shot() {
  local mode="$1" out="$2" marker="$3" log="$TMP/qs-$1.log"
  local state_theme="$TMP/home/.local/state/hexciri/current/theme"
  mkdir -p "$state_theme"
  if [ "$mode" = test ]; then
    cat > "$state_theme/shell.toml" <<'TOML'
[popups]
background = "#112233 #445566 45deg"
background-alpha = 1.0
border = "#ff0000"
border-alpha = 1.0
shadow-color = "#000000"
shadow-alpha = 0.6
shadow-blur = 8
shadow-offset-y = 4

[menu]
background = "#223344 #556677 30deg"
background-alpha = 1.0
selected-background = "#ff0000 #00ff00 0deg"
TOML
  else
    : > "$state_theme/shell.toml"
  fi
  XDG_RUNTIME_DIR="$XDG" WAYLAND_DISPLAY=wayland-1 HOME="$TMP/home" HEXCIRI_PATH="$FORK_OUT" \
    VISUAL_TEST="$mode" quickshell -p "$CFG" > "$log" 2>&1 &
  QPID=$!
  for _ in $(seq 1 80); do
    grep -q "$marker" "$log" 2>/dev/null && break
    if ! kill -0 "$QPID" 2>/dev/null; then break; fi
    sleep 0.05
  done
  if ! grep -q "$marker" "$log" 2>/dev/null; then
    cat "$log" >&2
    echo "FAIL: Quickshell visual fixture did not reach $marker ($mode)"
    exit 1
  fi
  sleep 0.4
  XDG_RUNTIME_DIR="$XDG" WAYLAND_DISPLAY=wayland-1 timeout "$TIMEOUT" grim "$out"
  [ -s "$out" ] || { echo "FAIL: grim captured no image ($mode)"; exit 1; }
  if grep -qE 'Failed to load configuration|Type .* unavailable|ReferenceError' "$log"; then
    cat "$log" >&2
    echo "FAIL: QML errors in visual fixture ($mode)"
    exit 1
  fi
  kill "$QPID" 2>/dev/null || true
  wait "$QPID" 2>/dev/null || true
  QPID=""
}
mkdir -p "$TMP/home/.local/state/hexciri/current/theme"
printf 'background = "#1a1b26"\nforeground = "#c0caf5"\naccent = "#7aa2f7"\nred = "#f7768e"\nyellow = "#e0af68"\ncolor0 = "#1a1b26"\ncolor7 = "#c0caf5"\ncolor4 = "#7aa2f7"\n' \
  > "$TMP/home/.local/state/hexciri/current/theme/colors.toml"
shot legacy "$TMP/legacy.png" "VISUAL_LEGACY_READY"
shot test "$TMP/test.png" "VISUAL_TEST_READY"

pix() { magick "$1" -format "%[pixel:p{$2,$3}]" info:; }
legacy_card="$(pix "$TMP/legacy.png" 80 80)"
test_card="$(pix "$TMP/test.png" 80 80)"
legacy_shadow="$(pix "$TMP/legacy.png" 234 85)"
test_shadow="$(pix "$TMP/test.png" 234 85)"
[ "$legacy_card" != "$test_card" ] || { echo "FAIL: test theme gradient did not change card pixels ($legacy_card)"; exit 1; }
[ "$legacy_shadow" != "$test_shadow" ] || { echo "FAIL: test theme shadow did not paint outside the card ($legacy_shadow)"; exit 1; }
# Legacy defaults must stay the plain color (no gradient/shadow: the corner
# card and the outside-edge pixel are the same solid surface).
[ "$legacy_card" = "#ff1a1b26" ] || [ "$legacy_card" = "srgb(26,27,38)" ] || { echo "FAIL: legacy card is not solid background: $legacy_card"; exit 1; }

# Full staged shell smoke load in the same headless compositor (test theme
# shell.toml with gradient surfaces + shadows + rounding_power).
mkdir -p "$TMP/home/.config/hexciri" "$TMP/home/.local/state/hexciri/current/theme"
cp "$FORK_OUT/config/shell.json" "$TMP/home/.config/hexciri/shell.json"
printf 'background = "#1a1b26"\nforeground = "#c0caf5"\naccent = "#7aa2f7"\nred = "#f7768e"\nyellow = "#e0af68"\ncolor0 = "#1a1b26"\ncolor7 = "#c0caf5"\ncolor4 = "#7aa2f7"\n' \
  > "$TMP/home/.local/state/hexciri/current/theme/colors.toml"
XDG_RUNTIME_DIR="$XDG" WAYLAND_DISPLAY=wayland-1 HOME="$TMP/home" HEXCIRI_PATH="$FORK_OUT" \
  timeout 5 quickshell -p "$FORK_OUT/shell" > "$TMP/full.log" 2>&1 &
QPID=$!
for _ in $(seq 1 80); do
  grep -q 'Configuration Loaded' "$TMP/full.log" 2>/dev/null && break
  if ! kill -0 "$QPID" 2>/dev/null; then break; fi
  sleep 0.05
done
if ! grep -q 'Configuration Loaded' "$TMP/full.log" 2>/dev/null; then
  cat "$TMP/full.log" >&2
  echo "FAIL: staged full shell did not load"
  exit 1
fi
if grep -qE 'Failed to load configuration|Type .* unavailable|ReferenceError' "$TMP/full.log"; then
  cat "$TMP/full.log" >&2
  echo "FAIL: staged full shell QML errors"
  exit 1
fi
kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
QPID=""

echo "visual test passed: legacy solid defaults ($legacy_card) vs test gradient ($test_card) + shadow ($legacy_shadow -> $test_shadow); staged shell loads test theme"
