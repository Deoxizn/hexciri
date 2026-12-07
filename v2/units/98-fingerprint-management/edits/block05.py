import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/lock/Service.qml"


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
    ('  property bool passwordPamConfigured: false\n  property bool fingerprintConfigured: false',
     '  property bool passwordPamConfigured: false\n  property int fingerprintLockGeneration: 0\n  property bool fingerprintChoiceChecked: false\n  property bool fingerprintConfigured: false',
     'lock: generation + choice-checked properties'),
    ("""  function refreshFingerprintStatus() {
    if (!fingerprintCheckProc.running) fingerprintCheckProc.running = true
  }""",
     """  function refreshFingerprintStatus() {
    if (!fingerprintCheckProc.running) {
      fingerprintCheckProc.generation = fingerprintLockGeneration
      fingerprintCheckProc.running = true
    }
  }""",
     'lock: probe carries its generation'),
    ("""  function applyFingerprintProbe(text) {
    var status = FingerprintModel.classifyProbe(text)
    if (status === "unknown") {
      if (fingerprintConfigured) return""",
     """  function applyFingerprintProbe(text, generation = fingerprintLockGeneration) {
    if (generation !== fingerprintLockGeneration) {
      if (lockRequested) Qt.callLater(root.refreshFingerprintStatus)
      return
    }
    const firstProbe = !fingerprintChoiceChecked
    fingerprintChoiceChecked = true
    var status = FingerprintModel.classifyProbe(text)
    if (status === "unknown") {
      if (fingerprintConfigured) {
        if (firstProbe && lockRequested && !fingerprintRetryTimer.running) startFingerprint()
        return
      }""",
     'lock: stale probes re-probe, first probe may start fingerprint'),
    ('    resetAuthenticationState()\n    lockRequested = true',
     '    resetAuthenticationState()\n    fingerprintLockGeneration += 1\n    fingerprintChoiceChecked = false\n    lockRequested = true',
     'lock: new lock bumps the generation'),
    ('    if (!lockRequested || !sessionLock.secure || !fingerprintConfigured || fingerprintPaused) return',
     '    if (!lockRequested || !sessionLock.secure || !fingerprintChoiceChecked || !fingerprintConfigured || fingerprintPaused) return',
     'lock: fingerprint waits for the choice check'),
    ("""  Process {
    id: fingerprintCheckProc
    command: ["bash", "-c", "if [[ -f /etc/pam.d/hexciri-lock-fingerprint ]] && command -v fprintd-list >/dev/null 2>&1; then LC_ALL=C fprintd-list \\"$USER\\" 2>&1; else echo no; fi"]
    stdout: StdioCollector { id: fingerprintCheckStdout; waitForEnd: true }
    onExited: root.applyFingerprintProbe(fingerprintCheckStdout.text)
  }""",
     """  Process {
    id: fingerprintCheckProc
    property int generation: 0
    command: ["bash", "-c", "if [[ ! -f $HOME/.local/state/hexciri/toggles/lock-fingerprint-off && -f /etc/pam.d/hexciri-lock-fingerprint ]] && command -v fprintd-list >/dev/null 2>&1; then LC_ALL=C fprintd-list \\"$USER\\" 2>&1; else echo no; fi"]
    stdout: StdioCollector { id: fingerprintCheckStdout; waitForEnd: true }
    onExited: root.applyFingerprintProbe(fingerprintCheckStdout.text, generation)
  }""",
     'lock: probe honours the unlock toggle + generation'),
    ('        fingerprint: root.fingerprintConfigured,\n        fingerprintUnavailable: root.fingerprintUnavailable,',
     '        fingerprint: root.fingerprintConfigured,\n        fingerprintPreferenceSupported: true,\n        fingerprintUnavailable: root.fingerprintUnavailable,',
     'lock: status reports fingerprintPreferenceSupported'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
for marker in ("fingerprintLockGeneration", "fingerprintChoiceChecked",
               "fingerprintPreferenceSupported: true",
               "lock-fingerprint-off"):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
