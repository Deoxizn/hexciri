import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/fingerprint/EnrollmentModel.js"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    if new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
REPLACEMENTS = [
    ('  var bare = ["enrolled", "matched", "done", "ready"].indexOf(kind) !== -1',
     '  var bare = ["enrolled", "matched", "done", "ready", "configured"].indexOf(kind) !== -1',
     'Model: configured is a bare event'),
    ("""  case "fail":
    return /^[a-z][a-z-]*$/.test(value) ? { kind: kind, value: value } : null
  case "finger":""",
     """  case "fail":
    return /^[a-z][a-z-]*$/.test(value) ? { kind: kind, value: value } : null
  case "selected":
    return value === "any" || FINGERS.indexOf(value) !== -1 ? { kind: kind, value: value } : null
  case "finger":""",
     'Model: selected event'),
    ("""  case "enrolled":
  case "matched":
  case "done":
  case "ready":""",
     """  case "enrolled":
  case "matched":
  case "done":
  case "configured":
  case "ready":""",
     'Model: configured parses'),
    ("""// How a failure is shown:""",
     """// Shared by enrollment and a separate verification of a saved print.
function retryText(hint, I18n) {
  switch (hint) {
  case "short": return I18n.t("fingerprint.retryShort")
  case "center": return I18n.t("fingerprint.retryCenter")
  case "lift": return I18n.t("fingerprint.retryLift")
  case "fast": return I18n.t("fingerprint.retryFast")
  case "nomatch": return I18n.t("fingerprint.retryNoMatch")
  case "again": return I18n.t("fingerprint.retryAgain")
  }
  return ""
}

// How a failure is shown:""",
     'Model: shared retryText'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
for marker in ('"configured"', 'case "selected":', 'function retryText'):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
