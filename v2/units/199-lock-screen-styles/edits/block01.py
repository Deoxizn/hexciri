import sys

root = sys.argv[1]
fp = root + "/shell/plugins/lock/Service.qml"

# Upstream #19336: a bound key (volume, power) lights the panel but never
# reaches the lock surface, so the paused fingerprint reader was not resumed
# and the blank timer was not re-armed. Blank only once input is idle, and wake
# the reader on the idle-to-active edge.
EDITS = [
    (
        """      // Only a password check in flight should hold the display up. The
      // fingerprint PAM stays armed for the whole lock, so gating on
      // `authenticating` here would keep the panel lit until unlock.
""",
        """      // Blank only once input is idle, so the next input, even a locked
      // binding that never reaches the lock view, is an idle-to-active
      // transition that wakes the reader. lockIdleMonitor blanks when the
      // quiet window ends.
      if (!lockIdleMonitor.isIdle) return
      // Only a password check in flight should hold the display up. The
      // fingerprint PAM stays armed for the whole lock, so gating on
      // `authenticating` here would keep the panel lit until unlock.
""",
        "blank only while input is idle",
    ),
    (
        """  // Hyprland lights the panel for any key, but a bound key like volume never
  // reaches the lock surface, so nothing re-arms the blank and the lock stays
  // lit. Blank once input has been quiet for the run-up and no countdown is
  // pending, so the resume run-up is left alone.
  IdleMonitor {
    id: lockIdleMonitor
    enabled: root.lockRequested
    timeout: idleBlankTimer.idleMs / 1000
    respectInhibitors: false
    onIsIdleChanged: {
      if (isIdle && root.lockRequested && !root.authenticatingPassword && !idleBlankTimer.running) root.runBlank()
    }
  }
""",
        """  // Hyprland lights the panel for any key, but a bound key like volume or
  // power never reaches the lock surface, so nothing re-arms the blank or
  // resumes the paused reader. Blank once input has been quiet for the run-up
  // and no countdown is pending, so the resume run-up is left alone; input
  // after a blank wakes the reader through the usual wake path.
  IdleMonitor {
    id: lockIdleMonitor
    enabled: root.lockRequested
    timeout: idleBlankTimer.idleMs / 1000
    respectInhibitors: false
    onIsIdleChanged: {
      if (!root.lockRequested) return
      if (isIdle) {
        if (!root.authenticatingPassword && !idleBlankTimer.running) root.runBlank()
      } else if (root.fingerprintPaused) {
        root.runWake()
      }
    }
  }
""",
        "idle monitor wakes the paused reader",
    ),
]

with open(fp) as f:
    s = f.read()
changed = 0
for old, new, label in EDITS:
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)
with open(fp, "w") as f:
    f.write(s)
print("lock fingerprint resume: %d edits applied" % changed)
