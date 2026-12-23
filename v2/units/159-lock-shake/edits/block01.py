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


edit('default/i18n/en/shell.json',
     '  "lock.checking": "Checking…",\n  "lock.enterPassword": "Enter Password",\n  "lock.fingerprintUnavailable": "Fingerprint reader unavailable",\n  "media.mediaSource": "Media source",\n  "media.next": "Next",\n  "media.nothingPlaying": "Nothing playing",\n',
     '  "lock.checking": "Checking…",\n  "lock.enterPassword": "Enter Password",\n  "lock.fingerprintUnavailable": "Fingerprint reader unavailable",\n  "lock.lockedSpoken": "Locked. Type your password, then press Return.",\n  "media.mediaSource": "Media source",\n  "media.next": "Next",\n  "media.nothingPlaying": "Nothing playing",\n',
     'default/i18n/en/shell.json hunk 1')

edit('shell/plugins/lock/LockView.qml',
     '  property string keyboardLayout: ""\n  property bool multipleKeyboardLayouts: false\n  property bool inputEnabled: true\n  property bool loadBackground: true\n  property string passwordText: ""\n  property bool syncingPasswordText: false\n',
     '  property string keyboardLayout: ""\n  property bool multipleKeyboardLayouts: false\n  property bool inputEnabled: true\n  // The compositor has confirmed the lock.\n  property bool secure: false\n  property bool loadBackground: true\n  property string passwordText: ""\n  property bool syncingPasswordText: false\n',
     'shell/plugins/lock/LockView.qml hunk 2')

edit('shell/plugins/lock/LockView.qml',
     '  // and forcing focus onto it would not stick until the check ends.\n  function restorePasswordFocus() {\n    if (inputEnabled && passwordInput.enabled && !passwordInput.activeFocus) forcePasswordFocus()\n  }\n\n  onPasswordTextChanged: syncPasswordText()\n',
     '  // and forcing focus onto it would not stick until the check ends.\n  function restorePasswordFocus() {\n    if (inputEnabled && passwordInput.enabled && !passwordInput.activeFocus) forcePasswordFocus()\n  }\n\n  // A screen reader finds only a password field here, so it is told that this\n  // is the lock, and why a password failed. Every display draws this view; the\n  // one with the keyboard speaks.\n  readonly property bool speaks: secure && inputEnabled && Window.active\n  onSpeaksChanged: speak()\n  onFailureMessageChanged: if (failureMessage.length > 0) speak()\n  function speak() {\n    if (speaks) root.Accessible.announce(failureMessage || Commons.I18n.t("lock.lockedSpoken"), Accessible.Assertive)\n  }\n\n  onPasswordTextChanged: syncPasswordText()\n',
     'shell/plugins/lock/LockView.qml hunk 3')

edit('shell/plugins/lock/Service.qml',
     '        keyboardLayout: root.keyboardLayout\n        multipleKeyboardLayouts: root.multipleKeyboardLayouts\n        inputEnabled: root.lockRequested\n        loadBackground: root.locked\n        passwordText: root.enteredPassword\n        onPasswordTextEdited: function(password) { root.enteredPassword = password }\n',
     '        keyboardLayout: root.keyboardLayout\n        multipleKeyboardLayouts: root.multipleKeyboardLayouts\n        inputEnabled: root.lockRequested\n        secure: sessionLock.secure\n        loadBackground: root.locked\n        passwordText: root.enteredPassword\n        onPasswordTextEdited: function(password) { root.enteredPassword = password }\n',
     'shell/plugins/lock/Service.qml hunk 4')

print("lock PR 24186: %d edits applied" % changed)
