#!/usr/bin/env python3
"""Unit 186 block16: Upstream #26175 — show signed battery watts in the top bar on request."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26175), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#26175)")


patch_file(
    "shell/plugins/panels/power/Model.js",
    [
        (
            """function batteryFraction(device) {
  return device && device.isPresent ? Math.max(0, Math.min(1, device.percentage)) : 0
}""",
            """function batteryFraction(device) {
  return device && device.isPresent ? Math.max(0, Math.min(1, device.percentage)) : 0
}

// UPower can report a positive magnitude in either direction. Use the
// battery's state for the sign, even if a weak charger is connected.
function barWatts(device, onBattery, states, fmt) {
  if (!device || !device.isPresent || !device.isLaptopBattery) return ""
  if (device.state !== states.Charging && device.state !== states.Discharging) return ""
  // On unplug, OnBattery can arrive before the new device reading.
  if (onBattery && device.state === states.Charging) return ""
  var watts = Math.abs(device.changeRate)
  if (!isFinite(watts) || watts <= 0.2) return ""
  var sign = device.state === states.Charging ? "+" : "−"
  return sign + localizeReading(Math.round(watts * 10) / 10 + "W", fmt)
}""",
        ),
        (
            """    batteryFraction: batteryFraction,
    isMachineBattery: isMachineBattery,""",
            """    batteryFraction: batteryFraction,
    barWatts: barWatts,
    isMachineBattery: isMachineBattery,""",
        ),
    ],
    "function barWatts(",
)

patch_file(
    "shell/plugins/panels/power/Panel.qml",
    [
        (
            """  readonly property bool showPercentage: setting("showPercentage", false) === true
  // With the percentage shown the button paints a text block wider than an
  // icon, so the open-panel mark takes the painted width instead of the
  // icon-sized fraction of the slot the fallback assumes.
  readonly property real openPanelIndicatorWidth: showPercentage && !button.vertical ? button.paintedContentWidth : 0""",
            """  readonly property bool showPercentage: setting("showPercentage", false) === true
  readonly property bool showWatts: setting("showWatts", false) === true
  // Let the open-panel mark span the whole label when one is shown.
  readonly property real openPanelIndicatorWidth: button.labelText !== "" ? button.paintedContentWidth : 0""",
        ),
        (
            """    labelText: root.batteryPresent && root.showPercentage && !vertical ? Commons.I18n.formatNumber(Math.round(root.batteryFraction * 100)) + "%" : """"",
            """    labelText: {
      if (!root.batteryPresent || vertical) return ""
      var percent = root.showPercentage ? Commons.I18n.formatNumber(Math.round(root.batteryFraction * 100)) + "%" : ""
      var watts = root.showWatts && !root.batteryFlowIdle
        ? Model.barWatts(UPower.displayDevice, root.discharging, root.upowerStates(), Commons.I18n.formatNumber) : ""
      return percent && watts ? percent + " · " + watts : percent || watts
    }""",
        ),
    ],
    "readonly property bool showWatts:",
)
