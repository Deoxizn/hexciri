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


edit('shell/plugins/lock/FingerprintModel.js',
     '// Leave enough idle time for fprintd to exit and clear a wedged claim.\nvar FPRINTD_IDLE_EXIT_MS = 30000\nvar ERROR_RETRY_CAP_MS = 40000\nvar UNAVAILABLE_AFTER = 3\n// Abort before the D-Bus claim timeout, while allowing slow device opens.\nvar REACH_TIMEOUT_MS = 20000\n',
     '// Leave enough idle time for fprintd to exit and clear a wedged claim.\nvar FPRINTD_IDLE_EXIT_MS = 30000\nvar ERROR_RETRY_CAP_MS = 40000\n// Re-probe gently after a definitive "no" while locked so a fail-closed\n// gate (for example, a closed lid) clears once it lifts.\nvar NEGATIVE_PROBE_RECHECK_MS = 10000\nvar UNAVAILABLE_AFTER = 3\n// Abort before the D-Bus claim timeout, while allowing slow device opens.\nvar REACH_TIMEOUT_MS = 20000\n',
     'shell/plugins/lock/FingerprintModel.js hunk 1')

edit('shell/plugins/lock/FingerprintModel.js',
     '    shouldNudge: shouldNudge,\n    ERROR_RETRY_BASE_MS: ERROR_RETRY_BASE_MS,\n    ERROR_RETRY_CAP_MS: ERROR_RETRY_CAP_MS,\n    FPRINTD_IDLE_EXIT_MS: FPRINTD_IDLE_EXIT_MS,\n    UNAVAILABLE_AFTER: UNAVAILABLE_AFTER,\n    REACH_TIMEOUT_MS: REACH_TIMEOUT_MS,\n',
     '    shouldNudge: shouldNudge,\n    ERROR_RETRY_BASE_MS: ERROR_RETRY_BASE_MS,\n    ERROR_RETRY_CAP_MS: ERROR_RETRY_CAP_MS,\n    NEGATIVE_PROBE_RECHECK_MS: NEGATIVE_PROBE_RECHECK_MS,\n    FPRINTD_IDLE_EXIT_MS: FPRINTD_IDLE_EXIT_MS,\n    UNAVAILABLE_AFTER: UNAVAILABLE_AFTER,\n    REACH_TIMEOUT_MS: REACH_TIMEOUT_MS,\n',
     'shell/plugins/lock/FingerprintModel.js hunk 2')

edit('shell/plugins/lock/Service.qml',
     '      if (fingerprintPam.active) fingerprintPam.abort()\n      settleFingerprintAttempt()\n      fingerprintRetryTimer.stop()\n    }\n  }\n\n',
     '      if (fingerprintPam.active) fingerprintPam.abort()\n      settleFingerprintAttempt()\n      fingerprintRetryTimer.stop()\n      if (lockRequested) {\n        fingerprintRecheckTimer.interval = FingerprintModel.NEGATIVE_PROBE_RECHECK_MS\n        fingerprintRecheckTimer.restart()\n      }\n    }\n  }\n\n',
     'shell/plugins/lock/Service.qml hunk 3')

print("PR 24258: %d edits applied" % changed)
