import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/plugins/lock/LockView.qml',
     '  property string passwordText: ""\n  property bool syncingPasswordText: false\n', '  property string passwordText: ""\n  property bool syncingPasswordText: false\n  property bool viewReady: false\n',
     'LockView: viewReady flag'),
    ('shell/plugins/lock/LockView.qml',
     '  onPasswordTextChanged: syncPasswordText()\n', '  onPasswordTextChanged: syncPasswordText()\n  // Shake on a wrong password, not on initial construction or reset to 0.\n  onFailedAttemptsChanged: {\n    if (!viewReady) return\n    if (failedAttempts > 0 && !Style.reduceMotion) {\n      shakeAnimation.restart()\n    } else {\n      shakeAnimation.stop()\n      shakeTransform.x = 0\n    }\n  }\n',
     'LockView: shake on failed-attempts change'),
    ('shell/plugins/lock/LockView.qml',
     '  Component.onCompleted: {\n    syncPasswordText()', '  Component.onCompleted: {\n    viewReady = true\n    syncPasswordText()',
     'LockView: mark view ready on completion'),
    ('shell/plugins/lock/LockView.qml',
     '      radius: Style.cornerRadius\n      clip: true\n', '      radius: Style.cornerRadius\n      clip: true\n\n      transform: Translate {\n        id: shakeTransform\n\n        // A head shaking no: four swings that die down, 250ms in all.\n        SequentialAnimation on x {\n          id: shakeAnimation\n          running: false\n          NumberAnimation { to: -14; duration: Style.duration(45); easing.type: Easing.OutQuad }\n          NumberAnimation { to: 12; duration: Style.duration(65); easing.type: Easing.InOutSine }\n          NumberAnimation { to: -8; duration: Style.duration(55); easing.type: Easing.InOutSine }\n          NumberAnimation { to: 4; duration: Style.duration(45); easing.type: Easing.InOutSine }\n          NumberAnimation { to: 0; duration: Style.duration(40); easing.type: Easing.OutQuad }\n        }\n      }\n',
     'LockView: shake transform on the password field'),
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
print("patch 159: %d file edits applied" % len(changed))
