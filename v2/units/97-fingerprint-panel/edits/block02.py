import json
import sys

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"
ANCHOR = '  "agents.windowWeekly": "Weekly",'
KEYS = '''  "fingerprint.allEnrolled": "All ten fingers are registered",
  "fingerprint.authorize": "Set up fingerprint authentication",
  "fingerprint.done": "Fingerprint registered",
  "fingerprint.failDenied": "Authorization was refused",
  "fingerprint.failDisconnected": "The reader was disconnected",
  "fingerprint.failDuplicate": "That finger is already registered",
  "fingerprint.failEnroll": "The scan stopped before it finished",
  "fingerprint.failFull": "The reader has no room for another fingerprint",
  "fingerprint.failNoMatch": "The new fingerprint didn't verify, so nothing else was changed",
  "fingerprint.failNoReader": "No fingerprint reader found",
  "fingerprint.failStopped": "Fingerprint setup stopped unexpectedly",
  "fingerprint.preparing": "Getting the reader ready",
  "fingerprint.retryAgain": "That one didn't read, try again",
  "fingerprint.retryCenter": "Not centered: use the middle of the sensor",
  "fingerprint.retryFast": "Too fast, try again",
  "fingerprint.retryLift": "Lift your finger off the sensor, then try again",
  "fingerprint.retryNoMatch": "No match, try again",
  "fingerprint.retryShort": "Too short, try again",
  "fingerprint.secure": "Securing your system",
  "fingerprint.swipe": "Swipe across the sensor",
  "fingerprint.swipeAgain": "Swipe again",
  "fingerprint.touch": "Touch the sensor",
  "fingerprint.touchAgain": "Lift and touch again",
  "fingerprint.verifySwipe": "Swipe once more to verify",
  "fingerprint.verifyTouch": "Touch once more to verify",'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
if '"fingerprint.allEnrolled"' in text and '"fingerprint.verifyTouch"' in text:
    print("i18n: fingerprint.* keys already present, skipping")
else:
    if text.count(ANCHOR) != 1:
        _die("i18n anchor occurs %d times, want exactly 1" % text.count(ANCHOR))
    text = text.replace(ANCHOR, ANCHOR + "\n" + KEYS, 1)
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (24 fingerprint.* keys)" % target)
try:
    parsed = json.loads(text)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("shell.json does not parse after edit: %s" % e)
missing = [k for k in ("fingerprint.allEnrolled", "fingerprint.authorize",
                       "fingerprint.done", "fingerprint.failNoReader",
                       "fingerprint.touch", "fingerprint.verifyTouch")
           if k not in parsed]
if missing:
    _die("shell.json missing fingerprint keys after edit: %s" % ", ".join(missing))
print("shell.json parses (%d keys, fingerprint.* present)" % len(parsed))
