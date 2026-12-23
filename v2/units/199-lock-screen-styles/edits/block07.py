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


edit('  property double sleepRequestedAtMs: 0\n  readonly property bool videoBackground: Util.isVideoPath(backgroundPath)\n  property bool strandedLock: false\n  property bool strandedLockResolved: false\n\n  readonly property bool locked: lockRequested || sessionLock.locked || sessionLock.secure\n',
     '  property double sleepRequestedAtMs: 0\n  readonly property bool videoBackground: Util.isVideoPath(backgroundPath)\n  property bool strandedLock: false\n  // Wake bookkeeping for input that arrives while the lock is blanked.\n  property double wokeAtMs: 0\n  property bool strandedLockResolved: false\n\n  readonly property bool locked: lockRequested || sessionLock.locked || sessionLock.secure\n',
     'lock wake hunk 1')

edit('\n  function runBlank() {\n    wakeKeyPending = true\n    wokenAtMs = 0\n    pauseFingerprint()\n    wokeAtMs = 0\n    if (!blankProcess.running) blankProcess.running = true\n',
     '\n  function runBlank() {\n    wakeKeyPending = true\n    pauseFingerprint()\n    wokeAtMs = 0\n    if (!blankProcess.running) blankProcess.running = true\n',
     'lock wake hunk 2')

print("lock wake vars: %d edits applied" % changed)
