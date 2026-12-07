import json
import sys

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"
# (anchor line, block to insert after it); order is the PR's alphabetical
# order, each anchor is a line patch 97 already wrote.
INSERTS = [
    # "add" sorts before "allEnrolled", so it goes before patch 97's
    # block, after the agents key 97 anchored on.
    ('  "agents.windowWeekly": "Weekly",',
     '  "fingerprint.add": "Add fingerprint",'),
    ('  "fingerprint.authorize": "Set up fingerprint authentication",',
     '  "fingerprint.authorizeScreenUnlock": "Enable fingerprint screen unlock",\n'
     '  "fingerprint.authorizeSudoDisable": "Disable fingerprint authentication for sudo",\n'
     '  "fingerprint.authorizeSudoEnable": "Enable fingerprint authentication for sudo",\n'
     '  "fingerprint.back": "Back",\n'
     '  "fingerprint.backToSaved": "Back to saved fingerprints",\n'
     '  "fingerprint.close": "Done",\n'
     '  "fingerprint.confirmRemove": "Remove %1 from this reader?",\n'
     '  "fingerprint.customSudo": "Your administrator manages the sudo authentication rules.",'),
    ('  "fingerprint.failStopped": "Fingerprint setup stopped unexpectedly",',
     '  "fingerprint.manageFailed": "The change could not be completed.",\n'
     '  "fingerprint.matched": "Fingerprint matched",\n'
     '  "fingerprint.name": "Fingerprint name",\n'
     '  "fingerprint.namedNoMatch": "No match for %1",\n'
     '  "fingerprint.numbered": "Finger %1",\n'
     '  "fingerprint.off": "Off",\n'
     '  "fingerprint.on": "On",'),
    ('  "fingerprint.preparing": "Getting the reader ready",',
     '  "fingerprint.readerFull": "Reader full",\n'
     '  "fingerprint.removeSaved": "Remove fingerprint",\n'
     '  "fingerprint.rename": "Rename",'),
    ('  "fingerprint.retryShort": "Too short, try again",',
     '  "fingerprint.saveName": "Save name",\n'
     '  "fingerprint.saved": "Saved fingerprints",\n'
     '  "fingerprint.savedNoMatch": "That fingerprint didn\u2019t match.",'),
    ('  "fingerprint.secure": "Securing your system",',
     '  "fingerprint.sudoScope": "Applies to all users with saved prints.",\n'
     '  "fingerprint.sudoSetting": "Use for sudo",'),
    ('  "fingerprint.touchAgain": "Lift and touch again",',
     '  "fingerprint.tryAgain": "Try again",\n'
     '  "fingerprint.unlockSetting": "Use for screen unlock",\n'
     '  "fingerprint.useSaved": "Use %1. %2",\n'
     '  "fingerprint.verifySaved": "Verify fingerprint",'),
]
WANT_KEYS = ["fingerprint.add", "fingerprint.authorizeScreenUnlock",
             "fingerprint.authorizeSudoDisable", "fingerprint.authorizeSudoEnable",
             "fingerprint.back", "fingerprint.backToSaved", "fingerprint.close",
             "fingerprint.confirmRemove", "fingerprint.customSudo",
             "fingerprint.manageFailed", "fingerprint.matched", "fingerprint.name",
             "fingerprint.namedNoMatch", "fingerprint.numbered", "fingerprint.off",
             "fingerprint.on", "fingerprint.readerFull", "fingerprint.removeSaved",
             "fingerprint.rename", "fingerprint.saveName", "fingerprint.saved",
             "fingerprint.savedNoMatch", "fingerprint.secure", "fingerprint.sudoScope",
             "fingerprint.sudoSetting", "fingerprint.tryAgain",
             "fingerprint.unlockSetting", "fingerprint.useSaved",
             "fingerprint.verifySaved"]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
for anchor, block in INSERTS:
    if block.split("\n")[0] in text:
        print("i18n: %s already present, skipping" % block.split('"')[1])
        continue
    if text.count(anchor) != 1:
        _die("i18n anchor occurs %d times, want exactly 1: %s" % (text.count(anchor), anchor))
    text = text.replace(anchor, anchor + "\n" + block, 1)
    applied += 1
try:
    parsed = json.loads(text)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("shell.json does not parse after edit: %s" % e)
missing = [k for k in WANT_KEYS if k not in parsed]
if missing:
    _die("shell.json missing management keys after edit: %s" % ", ".join(missing))
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d management key blocks)" % (target, applied))
print("shell.json parses (%d keys, fingerprint.* management keys present)" % len(parsed))
