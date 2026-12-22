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


edit('default/i18n/en/cli.json',
     '  "tui.removed": "TUI removed",\n  "tui.selectRemove": "Select TUI to remove",\n  "tui.windowStyle": "Window style",\n  "update.cannotStop": "You cannot stop the update once you start!",\n  "update.connectPower": "Make sure you\'re connected to power or have a full battery",\n  "update.continue": "Continue with update?",\n',
     '  "tui.removed": "TUI removed",\n  "tui.selectRemove": "Select TUI to remove",\n  "tui.windowStyle": "Window style",\n  "trim.title": "Turn on TRIM for your SSD",\n  "trim.why": "TRIM tells an SSD which space is free. Your disk encryption is blocking it, as on all older Omarchy installs. Without it, the SSD gets slower as it fills up, and the desktop can stutter when the disk is busy.",\n  "trim.does": "This lets TRIM through the encryption for good. Free space is trimmed once now, and from then on as you delete files. Your files stay as they are, and you don\'t need to restart.",\n  "trim.password": "You\'ll be asked for your password, then for the passphrase that unlocks your disk when the computer starts.",\n  "trim.duration": "Trimming usually takes a few minutes, and longer on a big or slow SSD. You can keep working, but things may stutter until it\'s done. If you stop it early, TRIM stays on.",\n  "trim.privacy": "One thing to know: with TRIM on, someone who takes the SSD out can tell how much of it is in use, but not what\'s on it. New Omarchy installs already work this way.",\n  "trim.confirm": "Turn on TRIM?",\n  "trim.turnOn": "Turn On",\n  "trim.notNow": "Not Now",\n  "trim.trimming": "Trimming free space...",\n  "trim.nothingToDo": "There\'s nothing to do: your disk already has TRIM, or can\'t use it.",\n  "trim.offer": "Make your SSD faster?",\n  "trim.offerBody": "Your disk encryption is holding it back. Fixing that usually takes a few minutes.",\n  "trim.offerOpen": "Tell Me More",\n  "update.cannotStop": "You cannot stop the update once you start!",\n  "update.connectPower": "Make sure you\'re connected to power or have a full battery",\n  "update.continue": "Continue with update?",\n',
     'default/i18n/en/cli.json hunk 1')

print("group D 204-camera-privacy: %d edits applied" % changed)
