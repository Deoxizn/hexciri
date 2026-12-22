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


edit('shell/Ui/TextField.qml',
     '  // text runs together. Space the dots apart, as the lock screen does, but\n  // only while there are dots so the placeholder keeps its normal spacing.\n  echoMode: _masked ? TextInput.Password : TextInput.Normal\n  passwordCharacter: "\\u25CF"\n  font.family: Style.font.family\n  font.pixelSize: Style.font.body\n',
     '  // text runs together. Space the dots apart, as the lock screen does, but\n  // only while there are dots so the placeholder keeps its normal spacing.\n  echoMode: _masked ? TextInput.Password : TextInput.Normal\n  // Qt asks the input method not to predict or learn the text only while it\n  // is masked, so a revealed password needs the same hints set explicitly.\n  inputMethodHints: password ? (Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase) : Qt.ImhNone\n  passwordCharacter: "\\u25CF"\n  font.family: Style.font.family\n  font.pixelSize: Style.font.body\n',
     'shell/Ui/TextField.qml hunk 1')

print("group D 199-lock-screen-styles: %d edits applied" % changed)
