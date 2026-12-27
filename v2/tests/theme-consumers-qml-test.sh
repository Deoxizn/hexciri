#!/usr/bin/env bash
# QML load + legacy/test theme primitive test for #8720 session 3 consumers.
# Usage: theme-consumers-qml-test.sh <FORK_OUT>
# Static checks always run. The live Quickshell check runs when Wayland is
# available (skips cleanly otherwise, e.g. headless installer runs).
set -euo pipefail

FORK_OUT="${1:?usage: theme-consumers-qml-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
SHELL="$FORK_OUT/shell"

fail() { echo "FAIL: $*" >&2; exit 1; }

need_file() { [ -f "$SHELL/$1" ] || fail "missing shell/$1"; }
for f in \
  Commons/BorderGeometry.js Commons/Color.qml Commons/Style.qml Commons/qmldir \
  Ui/CornerRectangle.qml Ui/SurfaceShadow.qml Ui/BorderSurface.qml Ui/BorderOverlay.qml Ui/qmldir \
  plugins/bar/Bar.qml plugins/clipboard/Clipboard.qml plugins/bar/widgets/Tray.qml plugins/agents/Panel.qml; do
  need_file "$f"
done

grep -Fq 'function effectiveRadius' "$SHELL/Commons/BorderGeometry.js" || fail "BorderGeometry effectiveRadius missing"
grep -Fq 'function surfacePath' "$SHELL/Commons/BorderGeometry.js" || fail "BorderGeometry surfacePath missing"
grep -Fq 'property real cornerRoundingPower: 2' "$SHELL/Commons/Style.qml" || fail "Style legacy rounding default missing"
grep -Fq 'applyRoundingPowerOption' "$SHELL/Commons/Style.qml" || fail "Style rounding_power live option missing"
grep -Fq 'function fillGradient' "$SHELL/Commons/Color.qml" || fail "Color fillGradient missing"
grep -Fq 'property var selectedBackgroundGradient' "$SHELL/Commons/Color.qml" || fail "Color menu selected gradient missing"
grep -Fq 'singleton Shadow 1.0 Shadow.qml' "$SHELL/Commons/qmldir" || fail "Commons qmldir Shadow missing"
grep -Fq 'CornerRectangle 1.0 CornerRectangle.qml' "$SHELL/Ui/qmldir" || fail "Ui qmldir CornerRectangle missing"
grep -Fq 'SurfaceShadow 1.0 SurfaceShadow.qml' "$SHELL/Ui/qmldir" || fail "Ui qmldir SurfaceShadow missing"

grep -Fq 'CornerRectangle' "$SHELL/plugins/clipboard/Clipboard.qml" || fail "Clipboard CornerRectangle missing"
grep -Fq 'shadowSection: "menu"' "$SHELL/plugins/clipboard/Clipboard.qml" || fail "Clipboard shadowSection missing"
grep -Fq 'fillGradient: Commons.Color.menu.backgroundGradient' "$SHELL/plugins/clipboard/Clipboard.qml" || fail "Clipboard card gradient missing"
grep -Fq 'CornerRectangle' "$SHELL/plugins/bar/widgets/Tray.qml" || fail "Tray CornerRectangle missing"
grep -Fq 'component StarterTile: CornerRectangle' "$SHELL/plugins/agents/Panel.qml" || fail "agents Panel StarterTile CornerRectangle missing"
grep -Fq 'Shadow.surfaceSpec("tooltip")' "$SHELL/plugins/bar/Bar.qml" || fail "Bar tooltip shadow missing"

# Optional live QML load: Quickshell in a temp config with qs.Commons/qe.Ui
# symlinked to the staged shell. Validates legacy defaults + test theme values.
if ! command -v quickshell >/dev/null 2>&1; then
  echo "QML load skipped (quickshell not installed); static checks passed"
  exit 0
fi
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
  echo "QML load skipped (no WAYLAND_DISPLAY); static checks passed"
  exit 0
fi
RUNTIME="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
case "${WAYLAND_DISPLAY:-}" in
  /*) WSOCK="$WAYLAND_DISPLAY" ;;
  *)  WSOCK="$RUNTIME/$WAYLAND_DISPLAY" ;;
esac
if [ ! -e "$WSOCK" ]; then
  echo "QML load skipped (Wayland socket missing: $WSOCK); static checks passed"
  exit 0
fi

TMP="$(mktemp -d)"
cleanup() {
  if [ -n "${QPID:-}" ]; then kill "$QPID" 2>/dev/null || true; wait "$QPID" 2>/dev/null || true; fi
  rm -rf "$TMP"
}
trap cleanup EXIT
ln -s "$SHELL/Commons" "$TMP/Commons"
ln -s "$SHELL/Ui" "$TMP/Ui"
cat > "$TMP/shell.qml" <<'EOF'
import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

ShellRoot {
  Item {
    width: 240
    height: 120
    CornerRectangle { id: legacyRect; width: 40; height: 40; color: "#112233"; radius: 8 }
    CornerRectangle { id: gradientRect; x: 50; width: 40; height: 40; radius: 8; color: "#223344"; fillGradient: Commons.Color.menu.selectedBackgroundGradient; roundingPower: 1.5 }
    BorderSurface { id: surface; x: 100; width: 60; height: 40; radius: 8; color: Commons.Color.popups.background; fillGradient: Commons.Color.popups.backgroundGradient; shadowSection: "popups" }
    readonly property var colorApi: Commons.Color
    Component.onCompleted: {
      var ok = true
      if (Style.cornerRoundingPower !== 2) ok = false
      if (Commons.Color.menu.backgroundGradient !== null) ok = false
      if (Commons.Color.popups.backgroundGradient !== null) ok = false
      if (Shadow.surfaceSpec("popups").enabled !== false) ok = false
      if (surface.shadowSpec !== null && surface.shadowSpec.enabled !== false) ok = false
      console.log(ok ? "CONSUMERS_QML_LEGACY_OK" : "CONSUMERS_QML_LEGACY_FAIL")
      colorApi.loadShell("[popups]\nbackground = \"#112233 #445566 45deg\"\nbackground-alpha = 0.8\nshadow-alpha = 0.5\nshadow-blur = 12\nshadow-offset-y = 4\n\n[menu]\nselected-background = \"#ff0000 #00ff00 0deg\"\n")
      Style.cornerRoundingPower = 1.5
      var testOk = true
      if (!Commons.Color.menu.selectedBackgroundGradient) testOk = false
      if (!Commons.Color.popups.backgroundGradient) testOk = false
      if (Commons.Color.menu.selectedBackgroundGradient && Commons.Color.menu.selectedBackgroundGradient.colors.length !== 2) testOk = false
      var spec = Shadow.surfaceSpec("popups")
      if (!spec.enabled || spec.left <= 0 || spec.top <= 0) testOk = false
      if (surface.shadowSpec === null || !surface.shadowSpec.enabled) testOk = false
      if (gradientRect.effectiveRadius <= 4) testOk = false
      console.log(testOk ? "CONSUMERS_QML_TEST_OK" : "CONSUMERS_QML_TEST_FAIL")
    }
  }
}
EOF
LOG="$TMP/quickshell.log"
quickshell -p "$TMP" >"$LOG" 2>&1 &
QPID=$!
for _ in $(seq 1 80); do
  if grep -q 'CONSUMERS_QML_LEGACY_' "$LOG" 2>/dev/null && grep -q 'CONSUMERS_QML_TEST_' "$LOG" 2>/dev/null; then break; fi
  if ! kill -0 "$QPID" 2>/dev/null; then break; fi
  sleep 0.1
done
kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
QPID=""
if grep -q 'Failed to load configuration\|Type .* unavailable\|ReferenceError' "$LOG"; then
  cat "$LOG" >&2
  fail "Quickshell failed to load the consumer QML test fixture"
fi
grep -Fq 'CONSUMERS_QML_LEGACY_OK' "$LOG" || { cat "$LOG" >&2; fail "legacy defaults failed in live QML"; }
grep -Fq 'CONSUMERS_QML_TEST_OK' "$LOG" || { cat "$LOG" >&2; fail "test theme values failed in live QML"; }
echo "QML load passed: legacy defaults + test theme (CornerRectangle/BorderSurface/Shadow)"
