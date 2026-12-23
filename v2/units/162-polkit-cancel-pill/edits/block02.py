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


edit('shell/plugins/polkit/PolkitAgent.qml',
     '  property color foreground: Commons.Color.polkit.text\n  property color border: Commons.Color.polkit.border\n  property color borderError: Commons.Color.polkit.borderError\n  property var borderSpec: Border.surfaceSpec("polkit", errorFlash ? "border-error" : "border", errorFlash ? borderError : border, Math.max(1, Style.space(2)), "border-alpha")\n  property color scrim: Commons.Color.polkit.scrim\n  readonly property int cornerRadius: Style.cornerRadius\n  property int contentMargin: Style.spacing.panelPadding\n',
     '  property color foreground: Commons.Color.polkit.text\n  property color border: Commons.Color.polkit.border\n  property color borderError: Commons.Color.polkit.borderError\n  property var borderSpec: Border.surfaceSpec("polkit", (errorFlash || fingerprintMismatch) ? "border-error" : "border", (errorFlash || fingerprintMismatch) ? borderError : border, Math.max(1, Style.space(2)), "border-alpha")\n  property color scrim: Commons.Color.polkit.scrim\n  readonly property int cornerRadius: Style.cornerRadius\n  property int contentMargin: Style.spacing.panelPadding\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 1')

edit('shell/plugins/polkit/PolkitAgent.qml',
     '  property string currentLabel: ""\n  property string currentPrompt: ""\n  property string currentSupplementary: ""\n  property bool responseRequired: false\n  property bool responseVisible: false\n  property bool failed: false\n  property bool errorFlash: false\n  // pam_fprintd appears in the polkit PAM stack (a sensor is enrolled).\n  property bool fingerprintConfigured: false\n  // Lid shut right now — the reader is physically unreachable, so we fall back\n  // to the password even when a sensor is enrolled. Refreshed per request.\n  property bool laptopClosed: false\n',
     '  property string currentLabel: ""\n  property string currentPrompt: ""\n  property string currentSupplementary: ""\n  property bool supplementaryIsError: false\n  property bool responseRequired: false\n  property bool responseVisible: false\n  property bool failed: false\n  property bool errorFlash: false\n  // Stays true while a fingerprint mismatch shakes the card without dropping\n  // out of fingerprintMode into the password field.\n  property bool fingerprintMismatch: false\n  property bool fingerprintFeedbackVisible: false\n  // pam_fprintd appears in the polkit PAM stack (a sensor is enrolled).\n  property bool fingerprintConfigured: false\n  property int fingerprintMaxTries: 3\n  property int fingerprintFailedAttempts: 0\n  // Lid shut right now — the reader is physically unreachable, so we fall back\n  // to the password even when a sensor is enrolled. Refreshed per request.\n  property bool laptopClosed: false\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 2')

edit('shell/plugins/polkit/PolkitAgent.qml',
     '\n  function loadPamConfig(raw) {\n    fingerprintConfigured = PolkitModel.fingerprintConfiguredFromPamConfig(raw)\n  }\n\n  function refreshLidState() {\n',
     '\n  function loadPamConfig(raw) {\n    fingerprintConfigured = PolkitModel.fingerprintConfiguredFromPamConfig(raw)\n    fingerprintMaxTries = PolkitModel.fingerprintMaxTriesFromPamConfig(raw)\n  }\n\n  function refreshLidState() {\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 3')

edit('shell/plugins/polkit/PolkitAgent.qml',
     '    currentLabel = ""\n    currentPrompt = ""\n    currentSupplementary = ""\n    responseRequired = false\n    responseVisible = false\n    failed = false\n    errorFlash = false\n    submitted = false\n    hideCancel()\n    passwordInput.text = ""\n',
     '    currentLabel = ""\n    currentPrompt = ""\n    currentSupplementary = ""\n    supplementaryIsError = false\n    responseRequired = false\n    responseVisible = false\n    failed = false\n    errorFlash = false\n    fingerprintMismatch = false\n    fingerprintFeedbackVisible = false\n    fingerprintFailedAttempts = 0\n    fingerprintFeedbackTimer.stop()\n    submitted = false\n    hideCancel()\n    passwordInput.text = ""\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 4')

edit('shell/plugins/polkit/PolkitAgent.qml',
     '    }\n    currentPrompt = String(flow.inputPrompt || "")\n    currentSupplementary = String(flow.supplementaryMessage || "")\n    responseRequired = !!flow.isResponseRequired\n    responseVisible = !!flow.responseVisible\n    failed = !!flow.failed\n',
     '    }\n    currentPrompt = String(flow.inputPrompt || "")\n    currentSupplementary = String(flow.supplementaryMessage || "")\n    supplementaryIsError = !!flow.supplementaryIsError\n    responseRequired = !!flow.isResponseRequired\n    responseVisible = !!flow.responseVisible\n    failed = !!flow.failed\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 5')

edit('shell/plugins/polkit/PolkitAgent.qml',
     '    }\n  }\n\n  Timer {\n    id: errorTimer\n    interval: 1200\n    repeat: false\n    onTriggered: root.errorFlash = false\n  }\n\n  SequentialAnimation {\n',
     '    }\n  }\n\n  function triggerFingerprintMismatch() {\n    fingerprintMismatch = true\n    fingerprintFeedbackVisible = true\n    fingerprintFailedAttempts += 1\n    fingerprintFeedbackTimer.restart()\n    shakeAnimation.restart()\n  }\n\n  function handleSupplementaryMessage() {\n    if (!fingerprintMode || currentSupplementary === "") return\n    if (supplementaryIsError) {\n      triggerFingerprintMismatch()\n    } else {\n      fingerprintFeedbackVisible = true\n      fingerprintFeedbackTimer.restart()\n    }\n  }\n\n  Timer {\n    id: errorTimer\n    interval: 1200\n    repeat: false\n    onTriggered: root.errorFlash = false\n  }\n\n  Timer {\n    id: fingerprintFeedbackTimer\n    interval: 1200\n    repeat: false\n    onTriggered: {\n      root.fingerprintMismatch = false\n      root.fingerprintFeedbackVisible = false\n    }\n  }\n\n  SequentialAnimation {\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 6')

edit('shell/plugins/polkit/PolkitAgent.qml',
     '\n    function onInputPromptChanged() { root.syncFromFlow() }\n    function onResponseVisibleChanged() { root.syncFromFlow() }\n    function onSupplementaryMessageChanged() { root.syncFromFlow() }\n    function onFailedChanged() { root.syncFromFlow() }\n\n    function onAuthenticationFailed() {\n',
     '\n    function onInputPromptChanged() { root.syncFromFlow() }\n    function onResponseVisibleChanged() { root.syncFromFlow() }\n    function onSupplementaryMessageChanged() {\n      root.syncFromFlow()\n      root.handleSupplementaryMessage()\n    }\n    function onFailedChanged() { root.syncFromFlow() }\n\n    function onAuthenticationFailed() {\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 7')

edit('shell/plugins/polkit/PolkitAgent.qml',
     '        text: "\\udb80\\ude37"\n        fontFamily: root.fontFamily\n        fontSize: Math.round(root.fieldHeight * 0.7)\n        color: root.errorFlash ? Commons.Color.polkit.textError : root.accent\n      }\n\n      Row {\n',
     '        text: "\\udb80\\ude37"\n        fontFamily: root.fontFamily\n        fontSize: Math.round(root.fieldHeight * 0.7)\n        color: (root.errorFlash || root.fingerprintMismatch) ? Commons.Color.polkit.textError : root.accent\n      }\n\n      Row {\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 8')

print("PR 24271: %d edits applied" % changed)
