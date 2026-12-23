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


edit('      fingerprintSleptWhilePaused = true\n      delayMs = Math.max(delayMs || 0, idleBlankTimer.resumeMs)\n    }\n    if (!unknownInput) wakeKeyPending = false\n    else if (wakeKeyPending) wokenAtMs = Date.now()\n    if (!wakeProcess.running) wakeProcess.running = true\n',
     '      fingerprintSleptWhilePaused = true\n      delayMs = Math.max(delayMs || 0, idleBlankTimer.resumeMs)\n    }\n    // Waking from a DPMS blank needs the same longer run-up as resume from\n    // suspend because external monitors can take several seconds to resync.\n    if (lockRequested && fingerprintPaused && !idleBlankTimer.running) {\n      delayMs = Math.max(delayMs || 0, idleBlankTimer.resumeMs)\n    }\n    if (!unknownInput) wakeKeyPending = false\n    else if (wakeKeyPending) wokenAtMs = Date.now()\n    if (!wakeProcess.running) wakeProcess.running = true\n',
     'dpms wake hunk 1')

print("DPMS wake run-up: %d edits applied" % changed)
