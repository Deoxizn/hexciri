import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/fingerprint/Enrollment.qml"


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
    ("""// The state of one fingerprint registration, driven by
// hexciri-setup-security-fingerprint-enroll. The view only reads this: which
// step, how many touches are in, and how it ended. Everything privileged
// happens in the one pkexec'd run of that helper.""",
     """// The state of one fingerprint registration, driven by
// hexciri-setup-security-fingerprint-enroll. The view only reads this: which
// step, how many touches are in, and how it ended. The first enrollment runs
// privileged setup. Additional enrollments run as the owner against one reader.""",
     'Enrollment: managed-add comment'),
    ('  property string finger: ""\n',
     '  property string finger: ""\n  property string managedReader: ""\n',
     'Enrollment: managedReader property'),
    ('  property bool cancelling: false\n  property bool pendingStart: false',
     '  property bool cancelling: false\n  signal managementRequested()\n  property bool configured: false\n  property bool pendingStart: false',
     'Enrollment: managementRequested + configured'),
    ('    pendingStart = true\n    pendingEnrolled = []',
     '    pendingStart = true\n    configured = false\n    pendingEnrolled = []',
     'Enrollment: begin resets configured'),
    ("""  function ready() {
    if (!pendingStart) return
    pendingStart = false
    enrolled = pendingEnrolled
    start()
  }""",
     """  function ready() {
    if (!pendingStart) return
    pendingStart = false
    enrolled = pendingEnrolled
    if (!demo && (enrolled.length || configured)) {
      managementRequested()
      return
    }
    start()
  }""",
     'Enrollment: existing enrollments go to management'),
    ("""  function cancel() {
    if (run.running) {""",
     """  function cancel() {
    managedReader = ""
    if (run.running) {""",
     'Enrollment: cancel clears managedReader'),
    ("""  function fail(code) {""",
     """  function resumeAfterFailure() {
    // A failed verifying touch may follow a successful enrollment. List the
    // same reader again so its newly saved print is available to verify.
    if (managedReader) {
      phase = "idle"
      managementRequested()
    } else begin()
  }

  function fail(code) {""",
     'Enrollment: resumeAfterFailure'),
    ("""        if (event.kind === "scan") root.scanType = event.value
        else if (event.kind === "finger") root.pendingEnrolled = root.pendingEnrolled.concat([event.value])""",
     """        if (event.kind === "configured") root.configured = true
        else if (event.kind === "scan") root.scanType = event.value
        else if (event.kind === "finger") root.pendingEnrolled = root.pendingEnrolled.concat([event.value])""",
     'Enrollment: status reports configured'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
# start(reader, slot): the whole function is replaced (span markers).
start_marker = "  function start() {"
end_marker = "\n  function cancel() {"
if "function start(reader, slot)" in text:
    print("Enrollment: start(reader, slot) already present, skipping")
else:
    si = text.find(start_marker)
    ei = text.find(end_marker)
    if si == -1 or ei == -1 or ei <= si:
        _die("Enrollment start() span markers not found (start %d, end %d)" % (si, ei))
    span = text[si:ei]
    if 'Model.suggestFinger(enrolled)' not in span or 'helper + " enroll " + finger' not in span:
        _die("Enrollment start() span does not hold the 97 body, refusing to replace")
    new_start = """  function start(reader, slot) {
    if (run.running) return
    managedReader = reader || ""
    if (reader) {
      stage = 0
      stages = 0
      scanType = ""
      hint = ""
      failure = ""
      dismissed = false
    }
    finger = slot || Model.suggestFinger(enrolled)
    if (finger === "") {
      phase = "full"
      return
    }
    cancelling = false
    phase = demo ? "setup" : "auth"
    var command = demo ? [helper, demoFails ? "demo-fail" : "demo", finger] : ["pkexec", helper, "enroll", finger]
    // The polkit agent labels the prompt for this exact command line with the
    // reason. The helper's stderr, and pkexec's own, is the log of this run.
    if (reader) {
      command = [Quickshell.env("HEXCIRI_PATH") + "/default/fingerprint/manage.py", "add", reader, finger]
    }
    run.command = ["bash", "-c", 'mkdir -p "${0%/*}"; [[ -z $1 ]] || hexciri-shell -q hexciri.polkit expect "$1" "$2"; shift 2; exec "$@" 2>"$0"',
      logPath, (demo || reader) ? "" : helper + " enroll " + finger, reason].concat(command)
    run.running = true
  }"""
    text = text[:si] + new_start + text[ei:]
    applied += 1
for marker in ("managedReader", "managementRequested", "resumeAfterFailure",
               "function start(reader, slot)", "manage.py"):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
