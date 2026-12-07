import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('default/hypr/bindings/utilities.lua',
     'o.bind("switch:off:Lid Switch", nil, "hexciri-hyprland-monitor-clamshell", { locked = true })', 'o.bind("switch:off:Lid Switch", nil, "hexciri-system-lid-open", { locked = true })',
     'utilities.lua: Lid Switch open wakes via lid-open'),
    ('default/hypr/bindings/utilities.lua',
     'o.bind("switch:off:Apple SMC power/lid events", nil, "hexciri-hyprland-monitor-clamshell", { locked = true })', 'o.bind("switch:off:Apple SMC power/lid events", nil, "hexciri-system-lid-open", { locked = true })',
     'utilities.lua: Apple SMC lid open wakes via lid-open'),
    ('default/hypr/bindings/utilities.lua',
     'o.bind("switch:off:cros_ec_buttons", nil, "hexciri-hyprland-monitor-clamshell", { locked = true })', 'o.bind("switch:off:cros_ec_buttons", nil, "hexciri-system-lid-open", { locked = true })',
     'utilities.lua: cros_ec lid open wakes via lid-open'),
    ('shell/plugins/lock/Service.qml',
     '  function armBlankTimer(delayMs) {\n    idleBlankTimer.interval = delayMs || idleBlankTimer.idleMs\n    idleBlankTimer.armedAt = Date.now()\n    idleBlankTimer.restart()\n  }', '  function armBlankTimer(delayMs) {\n    var now = Date.now()\n    var targetMs = delayMs || idleBlankTimer.idleMs\n    if (idleBlankTimer.running && idleBlankTimer.armedAt > 0) {\n      var elapsedMs = now - idleBlankTimer.armedAt\n      if (elapsedMs > idleBlankTimer.interval + 2000) targetMs = Math.max(targetMs, idleBlankTimer.resumeMs)\n      else if (elapsedMs >= 0 && idleBlankTimer.interval - elapsedMs > targetMs) return\n    }\n    idleBlankTimer.interval = targetMs\n    idleBlankTimer.armedAt = now\n    idleBlankTimer.restart()\n  }',
     'lock Service: armBlankTimer preserves a longer remaining resume window'),
    ('shell/plugins/lock/Service.qml',
     '  function runWake() {\n    if (!wakeProcess.running) wakeProcess.running = true\n    if (lockRequested) armBlankTimer()\n    resumeFingerprint()\n    nudgeFingerprint()\n  }', '  function runWake(delayMs) {\n    if (lockRequested && fingerprintPaused && fingerprintResumeTimer.running\n        && FingerprintModel.spannedSleep(Date.now() - fingerprintResumeTimer.lastTickMs, fingerprintResumeTimer.interval)) {\n      fingerprintResumeTimer.stop()\n      fingerprintSleptWhilePaused = true\n      delayMs = Math.max(delayMs || 0, idleBlankTimer.resumeMs)\n    }\n    if (!wakeProcess.running) wakeProcess.running = true\n    if (lockRequested) armBlankTimer(delayMs)\n    resumeFingerprint()\n    nudgeFingerprint()\n  }',
     'lock Service: runWake takes a delay and applies the resume grace'),
    ('shell/plugins/lock/Service.qml',
     '        // A panel blanked before the sleep stays dark through the resume, and\n        // opening the lid is no input that would light it.\n        if (!wakeProcess.running) wakeProcess.running = true\n        root.resumeFingerprint()\n        root.armBlankTimer(idleBlankTimer.resumeMs)', '        // A panel blanked before the sleep stays dark through the resume, and\n        // opening the lid is no input that would light it.\n        root.runWake(idleBlankTimer.resumeMs)',
     'lock Service: resume path wakes through runWake'),
    ('shell/plugins/lock/Service.qml',
     '    function isLocked(): string {\n      return root.currentlyLocked() ? "true" : "false"\n    }\n\n    function status(): string {', '    function isLocked(): string {\n      return root.currentlyLocked() ? "true" : "false"\n    }\n\n    function wake(): string {\n      if (!root.currentlyLocked()) return "unlocked"\n      root.runWake()\n      return "ok"\n    }\n\n    function status(): string {',
     'lock Service: lock wake IPC'),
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
print("patch 152: %d file edits applied" % len(changed))
