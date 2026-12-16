import sys

root = sys.argv[1]
fp = root + "/shell/plugins/lock/Service.qml"
changed = 0


def edit(old, new, label):
    global changed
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


# Upstream #23457: an IPC wake (lid open) armed no resume window and forced no
# frame commit, and a fingerprint PAM error could leave the screen lit.
edit("""  property bool fingerprintPaused: false
""",
     """  property bool fingerprintPaused: false
  property int wakeCommitTick: 0
""",
     "wake commit tick")

edit("""    if (!wakeProcess.running) wakeProcess.running = true
    if (lockRequested) armBlankTimer(delayMs)
""",
     """    if (!wakeProcess.running) wakeProcess.running = true
    if (lockRequested) {
      armBlankTimer(delayMs)
      wakeCommitTick += 1
      wakeCommitTimer.restart()
    }
""",
     "wake forces a commit and arms the resume window")

edit("""        onWakeRequested: root.runWake()
      }

    }
""",
     """        onWakeRequested: root.runWake()
      }

      // Force a fresh Wayland/DRM frame commit on wake (recovers msm DPU
      // enc40 frame_done_timeout without a full DPMS modeset).
      Rectangle {
        width: 1
        height: 1
        color: (root.wakeCommitTick % 2) ? "#01000000" : "#02000000"
      }
    }
""",
     "a 1px rectangle drives the frame commit")

edit("""    onPamMessage: {
      if (!messageIsError) root.noteFingerprintReachedDevice()
    }
""",
     """    onPamMessage: {
      if (!messageIsError) root.noteFingerprintReachedDevice()
      else if (root.lockRequested) root.armBlankTimer()
    }
""",
     "a fingerprint PAM error keeps the lock lit")

edit("""  Timer {
    id: idleBlankTimer
""",
     """  Timer {
    id: wakeCommitTimer
    interval: 250
    repeat: false
    onTriggered: {
      if (root.lockRequested) root.wakeCommitTick += 1
    }
  }

  Timer {
    id: idleBlankTimer
""",
     "follow-up commit 250ms after wake")

edit("""    function wake(): string {
      if (!root.currentlyLocked()) return "unlocked"
      root.runWake()
      return "ok"
    }
""",
     """    function wake(): string {
      if (!root.currentlyLocked()) return "unlocked"
      root.runWake(idleBlankTimer.resumeMs)
      return "ok"
    }
""",
     "IPC wake arms the full resume window")

print("lock wake commit: %d edits applied" % changed)
