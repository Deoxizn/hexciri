import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/plugins/services/idle/Service.qml',
     '  readonly property bool idleEnabled: stayAwakeStateLoaded && !stayAwake', '  readonly property bool idleEnabled: stayAwakeStateLoaded && !stayAwake && !appInhibited',
     'idle Service: app inhibitors gate idleEnabled'),
    ('shell/plugins/services/idle/Service.qml',
     '  property string lastEvent: "starting"\n  property string lastEventAt: ""\n', '  property string lastEvent: "starting"\n  property string lastEventAt: ""\n  // Apps holding org.freedesktop.ScreenSaver inhibits. They suppress idle like\n  // stay-awake without writing the user\'s stay-awake toggle.\n  property var appInhibitors: []\n  readonly property bool appInhibited: appInhibitors.length > 0\n',
     'idle Service: appInhibitors state'),
    ('shell/plugins/services/idle/Service.qml',
     '      stayAwakeStateLoaded: root.stayAwakeStateLoaded,\n      stayAwakeStatePath: root.stayAwakeStatePath,\n', '      stayAwakeStateLoaded: root.stayAwakeStateLoaded,\n      stayAwakeStatePath: root.stayAwakeStatePath,\n      appInhibitors: root.appInhibitors,\n',
     'idle Service: status lists appInhibitors'),
    ('shell/plugins/services/idle/Service.qml',
     '  function setIdleEnabled(value) {\n    return applyStayAwake(!value, true, "ipc")\n  }\n', '  function setIdleEnabled(value) {\n    return applyStayAwake(!value, true, "ipc")\n  }\n\n  function applyAppInhibitors(line) {\n    var inhibitors\n    try {\n      inhibitors = JSON.parse(line).inhibitors\n    } catch (error) {\n      return\n    }\n    if (!Array.isArray(inhibitors)) return\n\n    logEvent("app-inhibitors", inhibitors.map(function(inhibitor) { return inhibitor.app }).join(", ") || "none")\n    root.appInhibitors = inhibitors\n  }\n\n  onAppInhibitedChanged: {\n    if (appInhibited) {\n      if (screensaverProcess.running) screensaverProcess.running = false\n      if (root.screensaverStartedThisCycle) screensaverStopProcess.running = true\n      cancelIdleCycle("app-inhibit")\n    } else {\n      Qt.callLater(root.handleIdleChanged)\n    }\n  }\n',
     'idle Service: applyAppInhibitors + inhibit handling'),
    ('shell/plugins/services/idle/Service.qml',
     '  Process {\n    id: stayAwakeStateProbe', '  Process {\n    id: screensaverInhibitService\n    command: ["/usr/bin/python3", Quickshell.env("HEXCIRI_PATH") + "/shell/plugins/services/idle/screensaver.py"]\n    // The helper exits when this pipe closes, so it cannot outlive the shell.\n    stdinEnabled: true\n    running: true\n    stdout: SplitParser {\n      onRead: function(line) { root.applyAppInhibitors(line) }\n    }\n    onExited: function(exitCode, exitStatus) {\n      root.logEvent("process-exit", "screensaver-inhibit exitCode=" + exitCode + " status=" + exitStatus)\n      root.appInhibitors = []\n      if (exitCode !== 78) screensaverInhibitRestart.restart()\n    }\n  }\n\n  Timer {\n    id: screensaverInhibitRestart\n    interval: 5000\n    repeat: false\n    onTriggered: screensaverInhibitService.running = true\n  }\n\n  Process {\n    id: stayAwakeStateProbe',
     'idle Service: screensaver inhibit helper process + restart timer'),
    ('shell/plugins/services/idle/Service.qml',
     '    function toggle(): string {\n      return root.setIdleEnabled(!root.idleEnabled)\n    }', '    function toggle(): string {\n      return root.setIdleEnabled(root.stayAwake)\n    }',
     'idle Service: toggle flips stayAwake directly'),
    # Upstream #22805 (2026-12-11): non-numeric idle settings coerced to 0
    # and silently disabled the screensaver/lock. Explicit 0 still works.
    ('shell/plugins/services/idle/IdleModel.js',
     r'''function secondsFromConfig(value, fallback) {
  var n = Number(value)''',
     r'''function secondsFromConfig(value, fallback) {
  if (typeof value === "string") {
    if (value.trim() === "") return fallback
  } else if (typeof value !== "number") {
    return fallback
  }
  var n = Number(value)''',
     'idle model: reject non-numeric timeouts, keep explicit zero'),
    # Upstream #16368 (2026-12-11): while locked the lock owns the displays.
    # A wake from the idle service would leave them lit behind it.
    ('shell/plugins/services/idle/Service.qml',
     r'''    if (root.idledThisCycle) runProcess(wakeProcess, "wake", "hexciri-system-wake")''',
     r'''    if (root.idledThisCycle) runProcess(wakeProcess, "wake", "[[ $(hexciri-shell lock isLocked 2>/dev/null) == \"true\" ]] || hexciri-system-wake")''',
     'idle Service: no wake behind a locked session'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 154: %d file edits applied" % len(changed))
