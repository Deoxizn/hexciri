import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if new == "":
        if old not in s:
            print("%s: already present, skipping" % label)
            return
    elif old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


MODEL = "shell/plugins/services/idle/IdleModel.js"
SERVICE = "shell/plugins/services/idle/Service.qml"

# Upstream #23027: screensaver and lock timeouts can follow the active power profile.
edit(MODEL,
     "\n// 0 means the action is disabled, not \"fire immediately\".",
     "\nfunction profileSeconds(config, profile, action, fallback) {\n"
     "  var base = secondsFromConfig(config[action], fallback)\n"
     "  var values = config.profiles && config.profiles[profile]\n"
     "  var value = values && values[action]\n"
     "  // Avoid coercing null, false or an empty string to a disabled lock.\n"
     "  if (typeof value !== \"number\" && !(typeof value === \"string\" && value.trim())) return base\n"
     "  return secondsFromConfig(value, base)\n"
     "}\n\n"
     "// 0 means the action is disabled, not \"fire immediately\".",
     "IdleModel.js: profileSeconds helper")

edit(MODEL,
     "  module.exports = {\n    secondsFromConfig: secondsFromConfig,\n",
     "  module.exports = {\n    profileSeconds: profileSeconds,\n    secondsFromConfig: secondsFromConfig,\n",
     "IdleModel.js: export profileSeconds")

edit(SERVICE,
     "  readonly property var idleConfig: shell && shell.shellConfig && shell.shellConfig.idle\n"
     "    ? shell.shellConfig.idle : (shell && shell.idleConfig ? shell.idleConfig : ({}))\n"
     "  readonly property int screensaverTimeoutSeconds: secondsFromConfig(idleConfig.screensaver, defaultScreensaverSeconds)\n"
     "  readonly property int lockTimeoutSeconds: secondsFromConfig(idleConfig.lock, defaultLockSeconds)\n",
     "  readonly property var idleConfig: shell && shell.shellConfig && shell.shellConfig.idle\n"
     "    ? shell.shellConfig.idle : (shell && shell.idleConfig ? shell.idleConfig : ({}))\n"
     "  readonly property var batteryService: idleConfig.profiles && shell && typeof shell.firstPartyServiceFor === \"function\"\n"
     "    ? shell.firstPartyServiceFor(\"hexciri.battery\") : null\n"
     "  readonly property string profile: batteryService ? batteryService.activePowerProfile : \"\"\n"
     "  readonly property int screensaverTimeoutSeconds: IdleModel.profileSeconds(idleConfig, profile, \"screensaver\", defaultScreensaverSeconds)\n"
     "  readonly property int lockTimeoutSeconds: IdleModel.profileSeconds(idleConfig, profile, \"lock\", defaultLockSeconds)\n",
     "idle Service: profile-aware timeouts")

edit(SERVICE,
     "  function secondsFromConfig(value, fallback) {\n"
     "    return IdleModel.secondsFromConfig(value, fallback)\n"
     "  }\n\n",
     "",
     "idle Service: drop secondsFromConfig wrapper")

edit(SERVICE,
     "  property bool idledThisCycle: false\n"
     "  property bool screensaverStartedThisCycle: false\n",
     "  property bool idledThisCycle: false\n"
     "  ElapsedTimer { id: cycleTime }\n"
     "  onProfileChanged: Qt.callLater(rescheduleProfile)\n\n"
     "  property bool screensaverStartedThisCycle: false\n",
     "idle Service: cycleTime and profile-change reschedule hook")

edit(SERVICE,
     "    logEvent(\"idle-cycle-start\", \"screensaver=\" + root.screensaverTimeoutSeconds + \" lock=\" + root.lockTimeoutSeconds)\n"
     "    root.idledThisCycle = true\n",
     "    logEvent(\"idle-cycle-start\", \"screensaver=\" + root.screensaverTimeoutSeconds + \" lock=\" + root.lockTimeoutSeconds)\n"
     "    cycleTime.restartMs()\n"
     "    root.idledThisCycle = true\n",
     "idle Service: track elapsed time in the idle cycle")

edit(SERVICE,
     "    if (root.lockEnabled) {\n"
     "      if (root.lockDelaySeconds === 0) lockSystem(\"lock-timeout-immediate\")\n"
     "      else {\n"
     "        lockTimer.interval = root.lockDelaySeconds * 1000\n"
     "        lockTimer.restart()\n"
     "      }\n"
     "    }\n"
     "  }\n\n"
     "  function cancelIdleCycle(reason) {\n",
     "    if (root.lockEnabled) {\n"
     "      if (root.lockDelaySeconds === 0) lockSystem(\"lock-timeout-immediate\")\n"
     "      else {\n"
     "        lockTimer.interval = root.lockDelaySeconds * 1000\n"
     "        lockTimer.restart()\n"
     "      }\n"
     "    }\n"
     "  }\n\n"
     "  function rescheduleProfile() {\n"
     "    if (!idledThisCycle || !idleEnabled) return\n"
     "    // The monitor fired after the first timeout. Keep that elapsed time\n"
     "    // when a power change enables an action or moves its deadline.\n"
     "    var elapsed = idleMonitor.timeout * 1000 + cycleTime.elapsedMs()\n"
     "    screensaverTimer.stop()\n"
     "    lockTimer.stop()\n"
     "    if (lockEnabled) {\n"
     "      lockTimer.interval = Math.max(1, lockTimeoutSeconds * 1000 - elapsed)\n"
     "      lockTimer.restart()\n"
     "      if (lockTimeoutSeconds * 1000 <= elapsed) return\n"
     "    }\n"
     "    if (screensaverEnabled && !screensaverStartedThisCycle) {\n"
     "      screensaverTimer.interval = Math.max(1, screensaverTimeoutSeconds * 1000 - elapsed)\n"
     "      screensaverTimer.restart()\n"
     "    }\n"
     "  }\n\n"
     "  function cancelIdleCycle(reason) {\n",
     "idle Service: reschedule running idle cycle on profile change")

print("23027 idle profiles: %d edits applied" % changed)
