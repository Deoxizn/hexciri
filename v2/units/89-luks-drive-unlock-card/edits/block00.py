import sys

root = sys.argv[1]
qml_path = root + "/shell/plugins/polkit/PolkitAgent.qml"

MARK_QML = "property string driveDevice"
MARK_JSON = '"polkit.unlockDrive"'


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _once(text, old, new, what, where):
    if text.count(old) != 1:
        _die('anchor for %s occurs %d times in %s, want exactly 1' % (what, text.count(old), where))
    return text.replace(old, new, 1)


try:
    with open(qml_path) as f:
        qml = f.read()
except FileNotFoundError:
    _die("%s not found in fork tree, cannot add the drive unlock card" % qml_path)

json_path = root + "/default/i18n/en/shell.json"
try:
    with open(json_path) as f:
        js = f.read()
except FileNotFoundError:
    _die("%s not found in fork tree, cannot add polkit.unlockDrive" % json_path)

qml_done = MARK_QML in qml
json_done = MARK_JSON in js
if qml_done and json_done:
    print("PolkitAgent.qml drive unlock card already present, skipping")
    print("shell.json polkit.unlockDrive already present, skipping")
elif qml_done or json_done:
    _die("partially patched tree: PolkitAgent.qml done=%s, shell.json done=%s; refusing to skip a half-applied patch 89" % (qml_done, json_done))
else:
    # E1. Drive state + one-card-at-a-time visibility.
    qml = _once(qml,
                '  property int shakeOffset: 0\n\n  readonly property bool dialogVisible: polkitAgent.isActive || closing\n',
                '  property int shakeOffset: 0\n\n'
                '  // The encrypted drive being asked for (hexciri-drive-unlock), not polkit:\n'
                '  // the card unlocks it with the password itself, so a wrong one is asked again.\n'
                '  property string driveDevice: ""\n'
                '  property string driveLabel: ""\n'
                '  // Drives waiting their turn, as { device, label }: one card at a time.\n'
                '  property var driveQueue: []\n\n'
                '  readonly property bool dialogVisible: polkitAgent.isActive || driveDevice !== "" || closing\n',
                "drive state properties", "PolkitAgent.qml")
    # E2. A drive's label stands alone: no polkit program is appended.
    qml = _once(qml,
                '  function authorizationLabel(message) {\n'
                '    if (currentLabel !== "") return currentLabel + " · " + PolkitModel.promptProgram(message)\n',
                '  function authorizationLabel(message) {\n'
                '    if (driveDevice !== "") return currentLabel\n'
                '    if (currentLabel !== "") return currentLabel + " · " + PolkitModel.promptProgram(message)\n',
                "authorizationLabel drive branch", "PolkitAgent.qml")
    # E3. The unlockDrive IPC method, next to expect(), on the
    # hexciri.polkit target bin/hexciri-drive-unlock already calls.
    qml = _once(qml,
                '  ShellIpc {\n'
                '    target: "hexciri.polkit"\n'
                '    function expect(program: string, label: string): string {\n'
                '      root.expected = { program: program, label: label, until: Date.now() + 60000 }\n'
                '      return "ok"\n'
                '    }\n'
                '  }\n',
                '  ShellIpc {\n'
                '    target: "hexciri.polkit"\n'
                '    function expect(program: string, label: string): string {\n'
                '      root.expected = { program: program, label: label, until: Date.now() + 60000 }\n'
                '      return "ok"\n'
                '    }\n'
                '    function unlockDrive(device: string, label: string): string {\n'
                '      root.queueDrive(device, label)\n'
                '      return "ok"\n'
                '    }\n'
                '  }\n',
                "ShellIpc unlockDrive", "PolkitAgent.qml")
    # E4. The drive queue: enqueue, take the next one, begin it, and
    # handle the unlock result (wrong passphrase shakes and re-asks).
    qml = _once(qml,
                '    if (responseRequired) submitted = false\n'
                '  }\n\n'
                '  function beginFlow() {\n',
                '    if (responseRequired) submitted = false\n'
                '  }\n\n'
                '  function queueDrive(device, label) {\n'
                '    if (device === driveDevice || driveQueue.some(function(d) { return d.device === device })) return\n'
                '    driveQueue = driveQueue.concat([{ device: device, label: label }])\n'
                '    nextDrive()\n'
                '  }\n\n'
                '  function nextDrive() {\n'
                '    if (driveDevice !== "" || polkitAgent.isActive || closing || driveQueue.length === 0) return\n'
                '    var next = driveQueue[0]\n'
                '    driveQueue = driveQueue.slice(1)\n'
                '    beginDrive(next.device, next.label)\n'
                '  }\n\n'
                '  function beginDrive(device, label) {\n'
                '    resetSnapshot()\n'
                '    driveDevice = device\n'
                '    driveLabel = label\n'
                '    currentLabel = I18n.t("polkit.unlockDrive").replace("%1", label)\n'
                '    responseRequired = true\n'
                '    Qt.callLater(refocus)\n'
                '  }\n\n'
                '  function driveChecked(device, exitCode, error) {\n'
                '    if (exitCode === 0) driveQueue = driveQueue.filter(function(d) { return d.device !== device })\n'
                '    // An answer for a drive no longer asked for (cancelled, or set aside for polkit).\n'
                '    if (device !== driveDevice) return\n'
                '    if (exitCode !== 0 && /Incorrect passphrase|No passphrase/.test(error)) {\n'
                '      triggerFailureFeedback()\n'
                '      return\n'
                '    }\n'
                '    if (exitCode !== 0) console.warn("hexciri drive unlock failed: " + error.trim())\n'
                '    driveDevice = ""\n'
                '    closing = true\n'
                '    closeTimer.restart()\n'
                '  }\n\n'
                '  function beginFlow() {\n',
                "drive queue functions", "PolkitAgent.qml")
    # E5. Polkit's own request takes the card; a drive being asked for
    # waits first in line.
    qml = _once(qml,
                '  function beginFlow() {\n'
                '    closeTimer.stop()\n',
                '  function beginFlow() {\n'
                '    // Polkit\'s own request takes the card; a drive being asked for waits first in line.\n'
                '    if (driveDevice !== "") {\n'
                '      driveQueue = [{ device: driveDevice, label: driveLabel }].concat(driveQueue)\n'
                '      driveDevice = ""\n'
                '    }\n'
                '    closeTimer.stop()\n',
                "beginFlow drive re-queue", "PolkitAgent.qml")
    # E6. Submit for a drive: udisksctl unlock over stdin, never argv.
    qml = _once(qml,
                '  function submitResponse() {\n'
                '    var flow = polkitAgent.flow\n',
                '  function submitResponse() {\n'
                '    if (driveDevice !== "") {\n'
                '      if (submitted) return\n'
                '      submitted = true\n'
                '      errorFlash = false\n'
                '      driveUnlock.secret = passwordInput.text\n'
                '      driveUnlock.device = driveDevice\n'
                '      driveUnlock.command = ["udisksctl", "unlock", "--no-user-interaction", "--block-device", driveDevice, "--key-file", "/dev/stdin"]\n'
                '      driveUnlock.stdinEnabled = true\n'
                '      driveUnlock.running = true\n'
                '      passwordInput.text = ""\n'
                '      keyCatcher.forceActiveFocus()\n'
                '      return\n'
                '    }\n'
                '    var flow = polkitAgent.flow\n',
                "submitResponse drive branch", "PolkitAgent.qml")
    # E7. Cancelling clears the drive being asked for.
    qml = _once(qml,
                '  function cancelRequest() {\n'
                '    var flow = polkitAgent.flow\n'
                '    passwordInput.text = ""\n',
                '  function cancelRequest() {\n'
                '    var flow = polkitAgent.flow\n'
                '    driveDevice = ""\n'
                '    passwordInput.text = ""\n',
                "cancelRequest drive clear", "PolkitAgent.qml")
    # E8. When the card closes, take the next queued drive.
    qml = _once(qml,
                '    onTriggered: {\n'
                '      closing = false\n'
                '      resetSnapshot()\n'
                '    }\n'
                '  }\n\n'
                '  Timer {\n'
                '    id: errorTimer\n',
                '    onTriggered: {\n'
                '      closing = false\n'
                '      resetSnapshot()\n'
                '      root.nextDrive()\n'
                '    }\n'
                '  }\n\n'
                '  Timer {\n'
                '    id: errorTimer\n',
                "closeTimer nextDrive", "PolkitAgent.qml")
    # E9. The unlock process: password over stdin, closing stdin ends it.
    qml = _once(qml,
                '    onExited: root.laptopClosed = String(laptopClosedOut.text || "").trim() === "closed"\n'
                '  }\n\n'
                '  PolkitAgent {\n',
                '    onExited: root.laptopClosed = String(laptopClosedOut.text || "").trim() === "closed"\n'
                '  }\n\n'
                '  // The password goes over stdin, never argv, and closing stdin ends it.\n'
                '  Process {\n'
                '    id: driveUnlock\n'
                '    property string secret: ""\n'
                '    property string device: ""\n'
                '    stderr: StdioCollector { id: driveUnlockError; waitForEnd: true }\n'
                '    onStarted: {\n'
                '      write(secret)\n'
                '      secret = ""\n'
                '      stdinEnabled = false\n'
                '    }\n'
                '    onExited: function(exitCode) { root.driveChecked(device, exitCode, String(driveUnlockError.text || "")) }\n'
                '  }\n\n'
                '  PolkitAgent {\n',
                "driveUnlock Process", "PolkitAgent.qml")
    # E10. When polkit goes quiet, take the next queued drive.
    qml = _once(qml,
                '    onIsActiveChanged: {\n'
                '      if (isActive) root.syncFromFlow()\n'
                '      else if (!root.closing) root.resetSnapshot()\n'
                '    }\n',
                '    onIsActiveChanged: {\n'
                '      if (isActive) root.syncFromFlow()\n'
                '      else if (!root.closing) {\n'
                '        root.resetSnapshot()\n'
                '        root.nextDrive()\n'
                '      }\n'
                '    }\n',
                "onIsActiveChanged nextDrive", "PolkitAgent.qml")

    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited PolkitAgent.qml on disk.
    for needle, want in (('property string driveDevice: ""', 1), ('property string driveLabel: ""', 1),
                   ('property var driveQueue: []', 1), ('function unlockDrive(device: string, label: string)', 1),
                   ('function queueDrive(device, label)', 1), ('function nextDrive()', 1),
                   ('function beginDrive(device, label)', 1), ('function driveChecked(device, exitCode, error)', 1),
                   ('    id: driveUnlock\n', 1), ('root.nextDrive()', 2), ('I18n.t("polkit.unlockDrive")', 1),
                   ('["udisksctl", "unlock", "--no-user-interaction", "--block-device", driveDevice, "--key-file", "/dev/stdin"]', 1)):
        if qml.count(needle) != want:
            _die('patched PolkitAgent.qml has %r %d times, want exactly %d' % (needle, qml.count(needle), want))
    if 'omarchy.polkit' in qml or 'omarchy-drive-unlock' in qml or 'omarchy drive unlock' in qml:
        _die('patched PolkitAgent.qml still carries an upstream omarchy name')
    with open(qml_path, "w") as f:
        f.write(qml)
    print("patched: shell/plugins/polkit/PolkitAgent.qml drive unlock card added")

    # E11. The i18n key the card reads (en only, as upstream ships it).
    js = _once(js,
               '  "polkit.enterPassword": "Enter password",\n',
               '  "polkit.enterPassword": "Enter password",\n'
               '  "polkit.unlockDrive": "Unlock %1",\n',
               "polkit.unlockDrive key", "shell.json")
    if js.count('"polkit.unlockDrive"') != 1:
        _die('patched shell.json has "polkit.unlockDrive" %d times, want exactly 1' % js.count('"polkit.unlockDrive"'))
    with open(json_path, "w") as f:
        f.write(js)
    print("patched: default/i18n/en/shell.json polkit.unlockDrive added")

# --- final on-disk validation: both edits present exactly once ---
with open(qml_path) as f:
    qml = f.read()
with open(json_path) as f:
    js = f.read()
if qml.count("property string driveDevice") != 1 or qml.count("function unlockDrive(device: string, label: string)") != 1:
    print("ERROR: PolkitAgent.qml drive unlock card missing on disk after edit", file=sys.stderr)
    sys.exit(1)
if js.count('"polkit.unlockDrive"') != 1:
    print("ERROR: shell.json polkit.unlockDrive missing on disk after edit", file=sys.stderr)
    sys.exit(1)
print("PolkitAgent.qml + shell.json edits verified on disk")
