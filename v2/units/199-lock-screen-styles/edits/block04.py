import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


edit('shell/plugins/lock/LockView.qml',
     '  property bool viewReady: false\n\n',
     '  property bool viewReady: false\n  // Asks the lock service whether a key press only woke the displays.\n  property var takeWakeKey: function() { return false }\n\n',
     'shell/plugins/lock/LockView.qml hunk 1')

edit('shell/plugins/lock/LockView.qml',
     '        Keys.onPressed: function(event) {\n          root.wakeRequested()\n          if (event.isAutoRepeat && root.dropsAutoRepeat(event.key)) {\n            event.accepted = true\n',
     '        Keys.onPressed: function(event) {\n          var wakeKey = !event.isAutoRepeat && root.takeWakeKey()\n          root.wakeRequested()\n          if (wakeKey || (event.isAutoRepeat && root.dropsAutoRepeat(event.key))) {\n            event.accepted = true\n',
     'shell/plugins/lock/LockView.qml hunk 2')

edit('shell/plugins/lock/Service.qml',
     '  property int knownScreenCount: 0\n  property bool previewVisible: false\n',
     '  property int knownScreenCount: 0\n  // Set while the lock has the displays off: the key that lights them again is\n  // not part of the password. wokenAtMs is when lockIdleMonitor reported input\n  // that may be that key, 0 until then.\n  property bool wakeKeyPending: false\n  property double wokenAtMs: 0\n  property bool previewVisible: false\n',
     'shell/plugins/lock/Service.qml hunk 3')

edit('shell/plugins/lock/Service.qml',
     '    fingerprintSleptWhilePaused = false\n    fingerprintRecheckTimer.stop()\n',
     '    fingerprintSleptWhilePaused = false\n    wakeKeyPending = false\n    fingerprintRecheckTimer.stop()\n',
     'shell/plugins/lock/Service.qml hunk 4')

edit('shell/plugins/lock/Service.qml',
     '\n  function runWake(delayMs) {\n    if (lockRequested && fingerprintPaused && fingerprintResumeTimer.running\n',
     "\n  // Only lockIdleMonitor wakes for input it can't name, which may be a key still\n  // on its way to the lock view. Any other wake (the lid, the pointer, a resume)\n  // is known not to be one, so the next key is already the password.\n  function runWake(delayMs, unknownInput) {\n    if (lockRequested && fingerprintPaused && fingerprintResumeTimer.running\n",
     'shell/plugins/lock/Service.qml hunk 5')

edit('shell/plugins/lock/Service.qml',
     '    }\n    if (!wakeProcess.running) wakeProcess.running = true\n',
     '    }\n    if (!unknownInput) wakeKeyPending = false\n    else if (wakeKeyPending) wokenAtMs = Date.now()\n    if (!wakeProcess.running) wakeProcess.running = true\n',
     'shell/plugins/lock/Service.qml hunk 6')

edit('shell/plugins/lock/Service.qml',
     '\n  function runBlank() {\n    pauseFingerprint()\n',
     '\n  // Whether a key press is the one that woke the displays. lockIdleMonitor can\n  // report the same press first and start the wake, so a press right behind that\n  // still counts. Only the first does: the rest is the password.\n  function takeWakeKey() {\n    if (!wakeKeyPending) return false\n    wakeKeyPending = false\n    return wokenAtMs === 0 || Date.now() - wokenAtMs < 250\n  }\n\n  function runBlank() {\n    wakeKeyPending = true\n    wokenAtMs = 0\n    pauseFingerprint()\n',
     'shell/plugins/lock/Service.qml hunk 7')

edit('shell/plugins/lock/Service.qml',
     '        onWakeRequested: root.runWake()\n      }\n',
     '        onWakeRequested: root.runWake()\n        takeWakeKey: root.takeWakeKey\n      }\n',
     'shell/plugins/lock/Service.qml hunk 8')

edit('shell/plugins/lock/Service.qml',
     '      } else if (root.fingerprintPaused) {\n        root.runWake()\n      }\n',
     '      } else if (root.fingerprintPaused) {\n        root.runWake(0, true)\n      }\n',
     'shell/plugins/lock/Service.qml hunk 9')

edit('shell/plugins/lock/Service.qml',
     '        root.resumeFingerprint()\n        if (root.lockRequested) root.armBlankTimer()\n',
     '        root.resumeFingerprint()\n        root.wakeKeyPending = false\n        if (root.lockRequested) root.armBlankTimer()\n',
     'shell/plugins/lock/Service.qml hunk 10')

print("wake key and adjusted OSD: %d edits applied" % changed)
