#!/usr/bin/env python3
"""Unit 186 block14: Upstream #25096 — share battery charge-rate and limit state across monitors.

Moves batteryInfo, chargeRateFresh, chargeLimitBusy, setActiveChargeLimit,
refreshBatteryInfo, and chargeLimitFinished into hexciri.battery so multiple
monitors share one authoritative charge-limit/rate state, with local fallback
when the service is unavailable.
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#25096), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#25096)")


patch_file(
    "shell/plugins/services/battery/BatteryModel.js",
    [
        (
            """if (typeof module !== "undefined") {
  module.exports = {
    batteryPercentage: batteryPercentage,
    isDischarging: isDischarging,
    shouldWarnLowBattery: shouldWarnLowBattery,
    parseActiveProfile: parseActiveProfile,
    profileAfterRead: profileAfterRead,
    shouldRearmChargeLimit: shouldRearmChargeLimit,
    parseUsage: parseUsage,
    parseUptime: parseUptime,
    recordUsage: recordUsage,
    shouldSaveUsage: shouldSaveUsage,
    shouldDismissLowBatteryWarning: shouldDismissLowBatteryWarning,
    shouldRearmLowBatteryWarning: shouldRearmLowBatteryWarning
  }
}""",
            """function batteryInfoAfterRead(current, raw, stale) {
  if (stale) return current
  var next = {}
  var lines = String(raw || "").split("\\n")
  for (var i = 0; i < lines.length; i++) {
    var idx = lines[i].indexOf("\\t")
    if (idx <= 0) continue
    next[lines[i].substring(0, idx)] = lines[i].substring(idx + 1).trim()
  }
  if (Object.keys(next).length === 0) return current
  if (!next.limit_state && current.limit_state) next.limit_state = current.limit_state
  return next
}

if (typeof module !== "undefined") {
  module.exports = {
    batteryPercentage: batteryPercentage,
    isDischarging: isDischarging,
    shouldWarnLowBattery: shouldWarnLowBattery,
    parseActiveProfile: parseActiveProfile,
    profileAfterRead: profileAfterRead,
    batteryInfoAfterRead: batteryInfoAfterRead,
    shouldRearmChargeLimit: shouldRearmChargeLimit,
    parseUsage: parseUsage,
    parseUptime: parseUptime,
    recordUsage: recordUsage,
    shouldSaveUsage: shouldSaveUsage,
    shouldDismissLowBatteryWarning: shouldDismissLowBatteryWarning,
    shouldRearmLowBatteryWarning: shouldRearmLowBatteryWarning
  }
}""",
        ),
    ],
    "function batteryInfoAfterRead(",
)

patch_file(
    "shell/plugins/services/battery/Service.qml",
    [
        (
            """  property int chargeLimitSignals: 0
  property bool lastOnBattery: power.onBattery""",
            """  property int chargeLimitSignals: 0
  property bool lastOnBattery: power.onBattery
  readonly property bool chargeRateFresh: !chargeRateSettle.running
  property var batteryInfo: ({})
  property bool batteryInfoRefreshPending: false
  readonly property bool chargeLimitBusy: limitWrite.running
  signal chargeLimitFinished(int exitCode)""",
        ),
        (
            """  function refreshChargeLimit() {
    topUpOnceFile.reread()
    chargeLimitSignals++
    checkTopUpOnceRearm()
  }""",
            """  function refreshChargeLimit() {
    topUpOnceFile.reread()
    chargeLimitSignals++
    checkTopUpOnceRearm()
    refreshBatteryInfo()
  }

  function setActiveChargeLimit(mode) {
    if (!mode || chargeLimitBusy) return
    if (batteryInfoProcess.running) batteryInfoRefreshPending = true
    batteryInfo = Object.assign({}, batteryInfo, { limit_state: mode })
    limitWrite.command = ["hexciri-battery-limit", mode]
    limitWrite.running = true
  }

  function refreshBatteryInfo() {
    if (chargeLimitBusy || batteryPercentage() < 0) return
    if (batteryInfoProcess.running) {
      batteryInfoRefreshPending = true
      return
    }
    batteryInfoRefreshPending = false
    batteryInfoProcess.running = true
  }""",
        ),
        (
            """  Process { id: chargeLimitProcess }""",
            """  Process { id: chargeLimitProcess }

  Process {
    id: limitWrite
    onExited: function(exitCode) {
      root.chargeLimitFinished(exitCode)
      Qt.callLater(root.refreshBatteryInfo)
    }
  }

  // Some batteries still report 0 W for several samples after charging starts.
  Timer {
    id: chargeRateSettle
    interval: 90000
  }

  Process {
    id: batteryInfoProcess
    command: ["hexciri-battery-status", "--shell"]
    stdout: StdioCollector {
      waitForEnd: true
      // A write can overtake this read and finish before the result arrives.
      onStreamFinished: root.batteryInfo = BatteryModel.batteryInfoAfterRead(
        root.batteryInfo, text, root.chargeLimitBusy || root.batteryInfoRefreshPending)
    }
    onExited: {
      // Deferred: the process still reports running while it signals exit.
      if (root.batteryInfoRefreshPending && !root.chargeLimitBusy) Qt.callLater(root.refreshBatteryInfo)
    }
  }""",
        ),
        (
            """      var wasOnBattery = root.lastOnBattery
      root.lastOnBattery = power.onBattery
      root.recordUsage(true)""",
            """      var wasOnBattery = root.lastOnBattery
      root.lastOnBattery = power.onBattery
      if (power.onBattery) chargeRateSettle.stop()
      else chargeRateSettle.restart()
      root.recordUsage(true)""",
        ),
        (
            """  Connections {
    target: root.power.displayDevice
    function onStateChanged() { root.checkTopUpOnceRearm() }""",
            """  Connections {
    target: root.power.displayDevice
    function onStateChanged() {
      if (!power.onBattery && power.displayDevice.state === UPowerDeviceState.Charging)
        chargeRateSettle.restart()
      root.checkTopUpOnceRearm()
    }""",
        ),
    ],
    "function setActiveChargeLimit(",
)

patch_file(
    "shell/plugins/panels/power/Panel.qml",
    [
        (
            """  property var batteryInfo: ({})
  readonly property var batteryService: bar && bar.shell && typeof bar.shell.firstPartyServiceFor === "function"
    ? bar.shell.firstPartyServiceFor("hexciri.battery") : null
  property var profiles: []
  property string activeProfile: ""
  property int profileIndex: 0
  property string activeChargeLimit: ""
  property string focusRow: "profile"
  property string chargeLimitError: ""
  property bool cursorActive: false""",
            """  property var _localBatteryInfo: ({})
  readonly property var batteryService: bar && bar.shell && typeof bar.shell.firstPartyServiceFor === "function"
    ? bar.shell.firstPartyServiceFor("hexciri.battery") : null
  readonly property bool sharedBattery: !!(batteryService && batteryService.batteryInfo !== undefined)
  readonly property var batteryInfo: sharedBattery ? batteryService.batteryInfo : _localBatteryInfo
  readonly property string activeChargeLimit: batteryInfo.limit_state || ""
  readonly property bool chargeLimitBusy: sharedBattery ? batteryService.chargeLimitBusy : limitProc.running
  property var profiles: []
  property string activeProfile: ""
  property int profileIndex: 0
  property string focusRow: "profile"
  property string chargeLimitError: ""
  property bool cursorActive: false""",
        ),
        (
            """  // False from the moment external power arrives until the battery has had
  // time to report a charge rate measured with it. Some batteries refresh
  // the rate only every half minute, and until then it reads 0 W.
  property bool chargeRateFresh: true
  onDischargingChanged: {
    chargeRateFresh = discharging
    if (discharging) chargeRateSettle.stop()
    else chargeRateSettle.restart()
  }
  Timer {
    id: chargeRateSettle
    interval: 90000
    onTriggered: root.chargeRateFresh = true
  }""",
            """  // Cloned widgets and installations without the battery service track AC locally.
  readonly property bool chargeRateFresh: sharedBattery ? batteryService.chargeRateFresh : !localChargeRateSettle.running
  onDischargingChanged: {
    if (sharedBattery) return
    if (discharging) localChargeRateSettle.stop()
    else localChargeRateSettle.restart()
  }
  Timer { id: localChargeRateSettle; interval: 90000 }
  onBatteryInfoChanged: {
    if (batteryInfo.limit_supported !== "1" && focusRow !== "profile") {
      focusRow = "profile"
    } else if (focusRow === "topup" && !chargeLimitEnabled) {
      focusRow = "limit"
    }
  }""",
        ),
        (
            """  function refreshBatteryInfo() {
    if (!batteryPresent) return
    if (batteryProc.running) {
      batteryRefreshPending = true
      return
    }
    batteryRefreshPending = false
    batteryProc.running = true
  }

  function refresh() {
    if (batteryPresent) {
      refreshBatteryInfo()
      usage = Model.usageChart(batteryService ? batteryService.usage : null, Math.floor(Date.now() / 1000))
    }
    if (profiles.length === 0 && !profilesProc.running) profilesProc.running = true
  }""",
            """  function refreshBatteryInfo() {
    if (!batteryPresent) return
    if (sharedBattery) {
      batteryService.refreshBatteryInfo()
      return
    }
    if (batteryProc.running) {
      batteryRefreshPending = true
      return
    }
    batteryRefreshPending = false
    batteryProc.running = true
  }

  function refresh() {
    if (batteryPresent) refreshBatteryInfo()
    refreshPanel()
  }

  function refreshPanel() {
    if (batteryPresent) {
      usage = Model.usageChart(batteryService ? batteryService.usage : null, Math.floor(Date.now() / 1000))
    }
    if (profiles.length === 0 && !profilesProc.running) profilesProc.running = true
  }""",
        ),
        (
            """    if (Object.keys(next).length === 0) return
    batteryInfo = next
    if (!limitProc.running && next.limit_state) {
      activeChargeLimit = next.limit_state
    }
    if (next.limit_supported !== "1" && focusRow !== "profile") {
      focusRow = "profile"
    } else if (focusRow === "topup" && !chargeLimitEnabled) {
      focusRow = "limit"
    }""",
            """    if (Object.keys(next).length === 0) return
    if (limitProc.running || !next.limit_state) next.limit_state = activeChargeLimit
    _localBatteryInfo = next""",
        ),
        (
            """  function setChargeLimit(mode) {
    if (!mode || limitProc.running || !chargeLimitSupported) return
    chargeLimitError = ""
    activeChargeLimit = mode
    if (mode === "off" && focusRow === "topup") focusRow = "limit"
    limitProc.command = ["hexciri-battery-limit", mode]
    limitProc.running = true
  }""",
            """  function setChargeLimit(mode) {
    if (!mode || chargeLimitBusy || !chargeLimitSupported) return
    chargeLimitError = ""
    if (sharedBattery) {
      batteryService.setActiveChargeLimit(mode)
    } else {
      _localBatteryInfo = Object.assign({}, batteryInfo, { limit_state: mode })
      limitProc.command = ["hexciri-battery-limit", mode]
      limitProc.running = true
    }
    if (mode === "off" && focusRow === "topup") focusRow = "limit"
  }

  function chargeLimitFinished(exitCode) {
    chargeLimitError = exitCode === 0 ? "" : Commons.I18n.t("power.chargeLimitFailed")
  }""",
        ),
        (
            """  Connections {
    target: root.batteryService
    function onActivePowerProfileChanged() {
      if (root.batteryService) root.syncActiveProfile(root.batteryService.activePowerProfile)
    }
    function onChargeLimitSignalsChanged() {
      if (root.opened) root.refresh()
      else root.refreshBatteryInfo()
    }
  }""",
            """  Connections {
    target: root.batteryService
    ignoreUnknownSignals: true
    function onActivePowerProfileChanged() {
      if (root.batteryService) root.syncActiveProfile(root.batteryService.activePowerProfile)
    }
    function onChargeLimitSignalsChanged() {
      if (root.opened) root.refreshPanel()
      if (!root.sharedBattery) root.refreshBatteryInfo()
    }
    function onChargeLimitFinished(exitCode) { root.chargeLimitFinished(exitCode) }
  }""",
        ),
        (
            """  Process {
    id: limitProc
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.chargeLimitError = Commons.I18n.t("power.chargeLimitFailed")
      } else {
        root.chargeLimitError = ""
      }
      root.refreshBatteryInfo()
    }
  }""",
            """  Process {
    id: limitProc
    onExited: function(exitCode) {
      root.chargeLimitFinished(exitCode)
      root.refreshBatteryInfo()
    }
  }""",
        ),
        (
            """                id: limitSwitch
                checked: root.chargeLimitEnabled
                busy: limitProc.running""",
            """                id: limitSwitch
                checked: root.chargeLimitEnabled
                busy: root.chargeLimitBusy""",
        ),
        (
            """                  id: topUpSwitch
                  checked: root.toppingUpOnce
                  busy: limitProc.running""",
            """                  id: topUpSwitch
                  checked: root.toppingUpOnce
                  busy: root.chargeLimitBusy""",
        ),
    ],
    "readonly property bool sharedBattery:",
)
