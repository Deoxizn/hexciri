#!/usr/bin/env python3
"""Unit 154 block03: Upstream #25922 — skip the idle screensaver on battery and in power-saver."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#25922), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#25922)")


patch_file(
    "shell/plugins/services/idle/IdleModel.js",
    [
        (
            "// 0 means the action is disabled, not \"fire immediately\". min(0, 300) would\n",
            "// Skip the animated idle screensaver on battery or in power-saver so idle\n"
            "// periods wait straight for lock/DPMS-off instead of rendering an animation.\n"
            "function shouldSuppressScreensaver(onBattery, powerProfile) {\n"
            '  return !!onBattery || String(powerProfile || "").trim() === "power-saver"\n'
            "}\n\n"
            "function effectiveScreensaverTimeout(configuredSeconds, suppressed) {\n"
            "  if (suppressed) return 0\n"
            "  return configuredSeconds > 0 ? configuredSeconds : 0\n"
            "}\n\n"
            "// 0 means the action is disabled, not \"fire immediately\". min(0, 300) would\n",
        ),
        (
            "    secondsFromConfig: secondsFromConfig,\n",
            "    secondsFromConfig: secondsFromConfig,\n"
            "    shouldSuppressScreensaver: shouldSuppressScreensaver,\n"
            "    effectiveScreensaverTimeout: effectiveScreensaverTimeout,\n",
        ),
    ],
    "function shouldSuppressScreensaver(",
)

patch_file(
    "shell/plugins/services/idle/Service.qml",
    [
        (
            "import Quickshell.Io\n",
            "import Quickshell.Io\nimport Quickshell.Services.UPower\n",
        ),
        (
            '  readonly property var batteryService: idleConfig.profiles && shell && typeof shell.firstPartyServiceFor === "function"\n'
            '    ? shell.firstPartyServiceFor("hexciri.battery") : null\n'
            '  readonly property string profile: batteryService ? batteryService.activePowerProfile : ""\n'
            '  readonly property int screensaverTimeoutSeconds: IdleModel.profileSeconds(idleConfig, profile, "screensaver", defaultScreensaverSeconds)\n'
            '  readonly property int lockTimeoutSeconds: IdleModel.profileSeconds(idleConfig, profile, "lock", defaultLockSeconds)\n'
            "  readonly property bool screensaverEnabled: screensaverTimeoutSeconds > 0\n"
            "  readonly property bool lockEnabled: lockTimeoutSeconds > 0\n"
            "  readonly property bool idleTimersEnabled: screensaverEnabled || lockEnabled\n"
            "  readonly property int firstIdleTimeoutSeconds: IdleModel.firstIdleTimeout(screensaverTimeoutSeconds, lockTimeoutSeconds)\n",
            "  // Read shell.services first so this binding re-evaluates if hexciri.battery\n"
            "  // registers after hexciri.idle.\n"
            '  readonly property var batteryService: shell && shell.services && typeof shell.firstPartyServiceFor === "function"\n'
            '    ? shell.firstPartyServiceFor("hexciri.battery") : null\n'
            "  // UPower.onBattery stays false on an underpowered charger/dock even while the\n"
            "  // battery is draining; check the display battery's discharging state as well.\n"
            "  readonly property bool onBattery: UPower.onBattery === true\n"
            "    || (!!UPower.displayDevice && UPower.displayDevice.isPresent\n"
            "      && UPower.displayDevice.state === UPowerDeviceState.Discharging)\n"
            '  readonly property string profile: batteryService ? String(batteryService.activePowerProfile || "") : ""\n'
            "  readonly property bool screensaverSuppressed: IdleModel.shouldSuppressScreensaver(onBattery, profile)\n"
            '  readonly property int configuredScreensaverSeconds: IdleModel.profileSeconds(idleConfig, profile, "screensaver", defaultScreensaverSeconds)\n'
            "  readonly property int screensaverTimeoutSeconds: IdleModel.effectiveScreensaverTimeout(configuredScreensaverSeconds, screensaverSuppressed)\n"
            '  readonly property int lockTimeoutSeconds: IdleModel.profileSeconds(idleConfig, profile, "lock", defaultLockSeconds)\n'
            "  readonly property bool screensaverEnabled: screensaverTimeoutSeconds > 0\n"
            "  readonly property bool lockEnabled: lockTimeoutSeconds > 0\n"
            "  readonly property bool idleTimersEnabled: screensaverEnabled || lockEnabled\n"
            "  // Keep IdleMonitor's timeout anchored to the configured timings so power\n"
            "  // transitions do not recreate the Wayland notification and reset the elapsed\n"
            "  // idle countdown toward lock.\n"
            "  readonly property int firstIdleTimeoutSeconds: IdleModel.firstIdleTimeout(configuredScreensaverSeconds, lockTimeoutSeconds)\n",
        ),
        (
            "    if (root.idleEnabled) {\n"
            '      root.logEvent("idle-monitor-rearm", "timeout=" + timeout)\n',
            "    if (root.idleEnabled && root.idleTimersEnabled) {\n"
            '      root.logEvent("idle-monitor-rearm", "timeout=" + timeout)\n',
        ),
        (
            "  function handleScreensaverExited() {\n",
            "  function stopActiveScreensaver() {\n"
            "    screensaverTimer.stop()\n"
            "    screensaverLaunchGraceTimer.stop()\n"
            "    if (root.screensaverStartedThisCycle || screensaverProcess.running) {\n"
            "      root.screensaverStartedThisCycle = false\n"
            "      if (screensaverProcess.running) screensaverProcess.running = false\n"
            "      screensaverStopProcess.running = true\n"
            "    }\n"
            "  }\n\n"
            "  function handleScreensaverExited() {\n",
        ),
        (
            "      screensaver: root.screensaverTimeoutSeconds,\n",
            "      screensaver: root.screensaverTimeoutSeconds,\n"
            "      screensaverConfigured: root.configuredScreensaverSeconds,\n"
            "      screensaverSuppressed: root.screensaverSuppressed,\n"
            "      onBattery: root.onBattery,\n"
            "      powerProfile: root.profile,\n",
        ),
        (
            "  onAppInhibitedChanged: {\n"
            "    if (appInhibited) {\n"
            "      if (screensaverProcess.running) screensaverProcess.running = false\n"
            "      if (root.screensaverStartedThisCycle) screensaverStopProcess.running = true\n"
            '      cancelIdleCycle("app-inhibit")\n',
            "  onAppInhibitedChanged: {\n"
            "    if (appInhibited) {\n"
            "      stopActiveScreensaver()\n"
            '      cancelIdleCycle("app-inhibit")\n',
        ),
        (
            '  onIdleTimersEnabledChanged: if (!idleTimersEnabled) cancelIdleCycle("idle-timers-disabled")\n',
            "  // Stop an active idle screensaver immediately if power drops to battery or\n"
            "  // power-saver mid-cycle, while keeping the pending lock deadline intact.\n"
            "  onScreensaverSuppressedChanged: {\n"
            "    if (!screensaverSuppressed) return\n"
            "    if (root.screensaverStartedThisCycle || screensaverProcess.running || screensaverTimer.running) {\n"
            '      logEvent("screensaver-suppressed", root.onBattery ? "battery" : "power-saver")\n'
            "    }\n"
            "    stopActiveScreensaver()\n"
            "    if (root.idledThisCycle && !idleMonitor.isIdle) {\n"
            '      cancelIdleCycle("screensaver-suppressed")\n'
            "    }\n"
            "  }\n\n"
            "  onIdleTimersEnabledChanged: if (!idleTimersEnabled) {\n"
            "    stopActiveScreensaver()\n"
            '    cancelIdleCycle("idle-timers-disabled")\n'
            "  }\n",
        ),
    ],
    "screensaverSuppressed",
)
