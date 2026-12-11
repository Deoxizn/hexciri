import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/plugins/polkit/PolkitAgent.qml',
     '  property bool submitted: false\n', '  property bool submitted: false\n  property bool cancelRevealed: false\n',
     'PolkitAgent: cancelRevealed state'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '  readonly property bool dialogVisible: polkitAgent.isActive || driveDevice !== "" || closing\n', '  readonly property bool dialogVisible: polkitAgent.isActive || driveDevice !== "" || closing\n\n  onSubmittedChanged: if (submitted) hideCancel()\n\n  PointerMoveGate {\n    id: pointerGate\n    threshold: 8\n  }\n\n  function hideCancel() {\n    cancelRevealed = false\n    pointerGate.reset()\n  }\n',
     'PolkitAgent: hideCancel + pointer gate'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '    failed = false\n    errorFlash = false\n    submitted = false\n    passwordInput.text = ""\n  }\n\n  function syncFromFlow() {', '    failed = false\n    errorFlash = false\n    submitted = false\n    hideCancel()\n    passwordInput.text = ""\n  }\n\n  function syncFromFlow() {',
     'PolkitAgent: resetSnapshot hides the cancel pill'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '    closing = false\n    submitted = false\n    passwordInput.text = ""\n    refreshLidState()', '    closing = false\n    submitted = false\n    hideCancel()\n    passwordInput.text = ""\n    refreshLidState()',
     'PolkitAgent: beginFlow hides the cancel pill'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '    exclusionMode: ExclusionMode.Ignore\n\n    Rectangle {\n      anchors.fill: parent\n      color: root.scrim\n    }', '    exclusionMode: ExclusionMode.Ignore\n\n    HoverHandler {\n      onPointChanged: {\n        if (hovered && !root.cancelRevealed && pointerGate.moved(panel.contentItem, point.position)) {\n          root.cancelRevealed = true\n        }\n      }\n    }\n\n    Rectangle {\n      anchors.fill: parent\n      color: root.scrim\n    }',
     'PolkitAgent: mouse movement reveals the cancel pill'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '    MouseArea {\n      anchors.fill: parent\n      onClicked: root.refocus()\n    }\n\n    BorderSurface {', '    MouseArea {\n      anchors.fill: parent\n      onClicked: {\n        root.cancelRevealed = true\n        root.refocus()\n      }\n    }\n\n    BorderSurface {',
     'PolkitAgent: scrim click reveals the cancel pill'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '            activeFocusOnPress: true\n            clip: true', '            activeFocusOnPress: true\n            selectByMouse: true\n            clip: true',
     'PolkitAgent: password field selects by mouse'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '            onAccepted: root.submitResponse()\n            Keys.onPressed: function(event) {', '            onAccepted: root.submitResponse()\n            onTextEdited: root.hideCancel()\n            Keys.onPressed: function(event) {',
     'PolkitAgent: typing hides the cancel pill'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '            Keys.onPressed: function(event) {\n              if (event.key === Qt.Key_Escape) {\n                root.cancelRequest()\n                event.accepted = true\n              }\n            }\n          }', '            Keys.onPressed: function(event) {\n              if (event.key === Qt.Key_Escape) {\n                root.cancelRequest()\n                event.accepted = true\n              }\n            }\n\n            HoverHandler {\n              enabled: !passwordInput.readOnly\n              cursorShape: Qt.IBeamCursor\n            }\n          }',
     'PolkitAgent: I-beam cursor over the password field'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '          MouseArea {\n            anchors.fill: parent\n            acceptedButtons: Qt.LeftButton\n            enabled: passwordInput.visible\n            onClicked: passwordInput.forceActiveFocus()\n          }\n', '',
     'PolkitAgent: drop the focus-stealing MouseArea'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '        text: root.authorizationLabel(root.currentMessage)\n        color: root.foreground\n        font.family: root.fontFamily\n        font.pixelSize: Style.font.bodySmall\n        horizontalAlignment: Text.AlignHCenter\n        verticalAlignment: Text.AlignVCenter\n        elide: Text.ElideMiddle\n      }\n    }\n  }\n}', '        text: root.authorizationLabel(root.currentMessage)\n        color: root.foreground\n        font.family: root.fontFamily\n        font.pixelSize: Style.font.bodySmall\n        horizontalAlignment: Text.AlignHCenter\n        verticalAlignment: Text.AlignVCenter\n        elide: Text.ElideMiddle\n      }\n    }\n\n    Rectangle {\n      id: cancelPill\n      property real shown: root.cancelRevealed ? 1 : 0\n      Behavior on shown {\n        id: cancelShowing\n        enabled: root.dialogVisible\n        NumberAnimation {\n          duration: Style.duration(cancelShowing.targetValue > 0 ? 180 : 120)\n          easing.type: Easing.Bezier\n          easing.bezierCurve: Style.easeOut\n        }\n      }\n      visible: shown > 0\n      opacity: shown\n      width: Math.ceil(cancelText.implicitWidth) + Style.space(24)\n      height: Math.max(Style.space(28), Math.ceil(cancelText.implicitHeight) + Style.space(10))\n      anchors.horizontalCenter: card.horizontalCenter\n      anchors.top: card.bottom\n      anchors.topMargin: Style.space(10)\n      radius: root.cornerRadius\n      color: cancelMouse.containsMouse ? Qt.tint(root.background, Style.hoverFillFor(root.foreground, root.accent)) : root.background\n      transform: Translate { y: -Style.space(4) * (1 - cancelPill.shown) }\n\n      Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.InOutQuad } }\n\n      Text {\n        id: cancelText\n        textFormat: Text.PlainText\n        anchors.centerIn: parent\n        text: I18n.t("common.cancel")\n        color: root.foreground\n        opacity: cancelMouse.containsMouse ? 1.0 : 0.72\n        font.family: root.fontFamily\n        font.pixelSize: Style.font.bodySmall\n        Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.InOutQuad } }\n      }\n\n      MouseArea {\n        id: cancelMouse\n        anchors.fill: parent\n        enabled: root.cancelRevealed\n        hoverEnabled: true\n        cursorShape: Qt.PointingHandCursor\n        onClicked: root.cancelRequest()\n      }\n    }\n  }\n}',
     'PolkitAgent: cancel pill under the card'),
    ('shell/plugins/panels/fingerprint/Enrollment.qml',
     '  readonly property string helper: "hexciri-setup-security-fingerprint-enroll"\n', '  readonly property string helper: "hexciri-setup-security-fingerprint-enroll"\n  readonly property string packagedHelper: "/usr/share/hexciri/bin/" + helper\n  readonly property string policyPath: "/usr/share/polkit-1/actions/org.hexciri.setup-security-fingerprint-enroll.policy"\n',
     'Enrollment: packaged helper + policy paths'),
    ('shell/plugins/panels/fingerprint/Enrollment.qml',
     '    cancelling = false\n    phase = demo ? "setup" : "auth"\n    var command = demo ? [helper, demoFails ? "demo-fail" : "demo", finger] : ["pkexec", helper, "enroll", finger]\n    // The polkit agent labels the prompt for this exact command line with the\n    // reason. The helper\'s stderr, and pkexec\'s own, is the log of this run.\n    if (reader) {\n      command = [Quickshell.env("HEXCIRI_PATH") + "/default/fingerprint/manage.py", "add", reader, finger]\n    }\n    run.command = ["bash", "-c", \'mkdir -p "${0%/*}"; [[ -z $1 ]] || hexciri-shell -q hexciri.polkit expect "$1" "$2"; shift 2; exec "$@" 2>"$0"\',\n      logPath, (demo || reader) ? "" : helper + " enroll " + finger, reason].concat(command)\n    run.running = true', '    cancelling = false\n    phase = demo ? "setup" : "auth"\n    // The helper\'s stderr, and pkexec\'s own, is the log of this run.\n    if (demo || reader) {\n      var command = demo ? [helper, demoFails ? "demo-fail" : "demo", finger] : ["pkexec", helper, "enroll", finger]\n      // The polkit agent labels the prompt for this exact command line with the\n      // reason.\n      if (reader) {\n        command = [Quickshell.env("HEXCIRI_PATH") + "/default/fingerprint/manage.py", "add", reader, finger]\n      }\n      run.command = ["bash", "-c", \'mkdir -p "${0%/*}"; [[ -z $1 ]] || hexciri-shell -q hexciri.polkit expect "$1" "$2"; shift 2; exec "$@" 2>"$0"\',\n        logPath, "", reason].concat(command)\n    } else {\n      // The polkit policy for packagedHelper gives the prompt its reason\n      // without showing the command line. Before that policy is installed,\n      // fall back to the helper on PATH with a polkit label.\n      run.command = ["bash", "-c",\n        \'mkdir -p "${0%/*}"\\n\' +\n        \'if [[ -f $1 && -x $2 ]]; then\\n\' +\n        \'  exec pkexec "$2" enroll "$4" 2>"$0"\\n\' +\n        \'else\\n\' +\n        \'  hexciri-shell -q hexciri.polkit expect "$3 enroll $4" "$5"\\n\' +\n        \'  exec pkexec "$3" enroll "$4" 2>"$0"\\n\' +\n        \'fi\',\n        logPath, policyPath, packagedHelper, helper, finger, reason]\n    }\n    run.running = true',
     'Enrollment: policy-aware enroll command, demo/reader keep the old path'),
    ('shell/plugins/polkit/PolkitModel.js',
     '// A label a command asked for its next prompt (hexciri.polkit expect), when\n// this prompt is that one: pkexec running the program it named, before the\n// label went stale. Empty otherwise.\nfunction expectedLabel(message, expected, nowMs) {\n  if (!expected || !expected.label || nowMs > expected.until) return ""\n  var program = promptProgram(message)\n  return program !== "" && program === expected.program ? String(expected.label) : ""\n}', '// Bare program matching when pkexec truncates inside the executable name:\n// a prompt cut at 80 chars shows the first 38 and last 37 chars around\n// " ... ", so a long executable still matches by its head and tail.\nfunction matchesProgram(shown, want) {\n  var clean = want.replace(/^\\.\\//, "")\n  var bare = "/" + clean\n  if (shown.slice(-bare.length) === bare && shown.slice(0, shown.length - bare.length).indexOf(" ") === -1) return true\n  if (shown.length !== 80 || shown.indexOf(" ... ") !== 38) return false\n  var head = shown.slice(0, 38)\n  var tail = shown.slice(-37)\n  if (bare.length < 37 || tail !== bare.slice(-37)) return false\n  var wantExe = "/" + clean.split(" ")[0]\n  if (head.indexOf(" ") !== -1) return head.split(" ")[0].slice(-wantExe.length) === wantExe\n  var lastSlash = head.lastIndexOf("/")\n  return lastSlash !== -1 && wantExe.indexOf(head.slice(lastSlash)) === 0\n}\n\n// A label a command asked for its next prompt (hexciri.polkit expect), when\n// this prompt is that one: pkexec running the program it named, before the\n// label went stale. Empty otherwise.\nfunction expectedLabel(message, expected, nowMs) {\n  if (!expected || !expected.label || nowMs > expected.until) return ""\n  return matchesProgram(promptProgram(message), String(expected.program || "")) ? String(expected.label) : ""\n}',
     'PolkitModel: matchesProgram + expectedLabel uses it'),
    ('shell/plugins/polkit/PolkitModel.js',
     'function authorizationLabel(message, tr) {\n  var t = typeof tr === "function" ? tr : function(key, english) { return english }\n  var text = String(message || "")\n  var match = text.match(/^Authentication is (?:needed|required) to run [`\']([^`\']+)[`\'] as /i)\n  return match ? t("polkit.authorizeRunning", "Authorize running \'%1\'").replace("%1", match[1]) : text\n}', 'function authorizationLabel(message, tr) {\n  var t = typeof tr === "function" ? tr : function(key, english) { return english }\n  var text = String(message || "")\n  var match = text.match(/^Authentication is (?:needed|required) to run [`\']([^`\']+)[`\'] as /i)\n  // Fingerprint setup policy message, translated through the shell catalog.\n  if (text === "Set up fingerprint authentication")\n    return t("fingerprint.authorize", "Set up fingerprint authentication")\n  return match ? t("polkit.authorizeRunning", "Authorize running \'%1\'").replace("%1", match[1]) : text\n}',
     'PolkitModel: fingerprint setup message translates via fingerprint.authorize'),
    ('shell/plugins/polkit/PolkitModel.js',
     '    authorizationLabel: authorizationLabel,\n    promptProgram: promptProgram,\n    expectedLabel: expectedLabel\n  }\n}', '    authorizationLabel: authorizationLabel,\n    promptProgram: promptProgram,\n    matchesProgram: matchesProgram,\n    expectedLabel: expectedLabel\n  }\n}',
     'PolkitModel: export matchesProgram'),
    # Upstream #22772 (2026-12-11): keep IME composition out of the polkit
    # password field. NoEcho stops fcitx5/CJK composition from entering the
    # password, and the dots are hand-drawn so the hint can stay.
    ('shell/plugins/polkit/PolkitAgent.qml',
     '''        Item {
          width: parent.width - Style.space(40)
          height: root.fieldHeight

          TextInput {''',
     '''        Item {
          id: passwordField
          width: parent.width - Style.space(40)
          height: root.fieldHeight
          clip: true

          // Qt strips ImhHiddenText in Password mode. Paint the dots here
          // so NoEcho can keep the password hint.
          readonly property bool masked: !root.responseVisible
          readonly property bool mirrored: LayoutMirroring.enabled
          readonly property real dotWidth: passwordInput.length > 0 ? passwordDots.contentWidth / passwordInput.length : 0
          readonly property real cursorOffset: dotWidth * passwordInput.cursorPosition
          readonly property real visibleWidth: Math.max(0, width - Style.space(2))
          readonly property real maxScroll: Math.max(0, passwordDots.contentWidth - visibleWidth)
          property real scrollOffset: 0
          readonly property real caretInset: cursorOffset - scrollOffset

          // Keep the visible dots anchored while the caret stays in view.
          function revealCaret() {
            var offset = Math.max(cursorOffset - visibleWidth, Math.min(cursorOffset, scrollOffset))
            scrollOffset = Math.min(maxScroll, Math.max(0, offset))
          }

          onCursorOffsetChanged: revealCaret()
          onVisibleWidthChanged: revealCaret()
          onMaxScrollChanged: revealCaret()

          Rectangle {
            readonly property int offset: passwordField.mirrored ? passwordInput.length - passwordInput.selectionEnd : passwordInput.selectionStart
            x: passwordDots.x + offset * passwordField.dotWidth
            anchors.verticalCenter: passwordDots.verticalCenter
            width: (passwordInput.selectionEnd - passwordInput.selectionStart) * passwordField.dotWidth
            height: passwordDots.height
            color: passwordInput.selectionColor
            visible: passwordField.masked && width > 0
          }

          Text {
            id: passwordDots
            textFormat: Text.PlainText
            visible: passwordField.masked
            x: passwordField.mirrored ? parent.width - contentWidth + passwordField.scrollOffset : -passwordField.scrollOffset
            anchors.verticalCenter: parent.verticalCenter
            text: passwordField.masked ? "\\u2022".repeat(passwordInput.length) : ""
            color: passwordInput.color
            font: passwordInput.font
          }

          TextInput {''',
     'PolkitAgent: NoEcho password field with drawn dots'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '''            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter''',
     '''            anchors.fill: parent
            horizontalAlignment: passwordField.masked ? TextInput.AlignLeft : undefined
            leftPadding: passwordField.masked && !passwordField.mirrored ? passwordField.caretInset : 0
            rightPadding: passwordField.masked && passwordField.mirrored ? passwordField.caretInset + 1 : 0
            verticalAlignment: TextInput.AlignVCenter''',
     'PolkitAgent: masked field padding follows the caret'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '''            echoMode: root.responseVisible ? TextInput.Normal : TextInput.Password
            passwordCharacter: "\\u2022"''',
     '''            echoMode: root.responseVisible ? TextInput.Normal : TextInput.NoEcho''',
     'PolkitAgent: NoEcho instead of Password'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '''            Keys.onPressed: function(event) {
              if (event.key === Qt.Key_Escape) {
                root.cancelRequest()
                event.accepted = true
              }
            }''',
     '''            Keys.onPressed: function(event) {
              if (event.key === Qt.Key_Escape) {
                root.cancelRequest()
                event.accepted = true
                return
              }
              if (!passwordField.masked || readOnly) return

              // NoEcho leaves Qt's text layout empty, so move by mask positions.
              var key = Util.readingKey(event)
              var modifiers = event.modifiers & ~Qt.KeypadModifier
              var selecting = (modifiers & Qt.ShiftModifier) !== 0
              var wholeField = (modifiers & Qt.ControlModifier) !== 0
              if ((key === Qt.Key_Left || key === Qt.Key_Right) && !(modifiers & ~(Qt.ShiftModifier | Qt.ControlModifier))) {
                var forward = key === Qt.Key_Right
                var next = wholeField ? (forward ? length : 0) : Math.max(0, Math.min(length, cursorPosition + (forward ? 1 : -1)))
                if (selecting) moveCursorSelection(next)
                else if (!wholeField && selectionStart !== selectionEnd) cursorPosition = forward ? selectionEnd : selectionStart
                else cursorPosition = next
                event.accepted = true
              } else if (selectionStart === selectionEnd) {
                // Give Qt a selection so its normal deletion shortcuts can act.
                if (key === Qt.Key_Delete && (modifiers === Qt.NoModifier || modifiers === Qt.ControlModifier) && cursorPosition < length) {
                  moveCursorSelection(wholeField ? length : cursorPosition + 1)
                } else if (key === Qt.Key_Backspace && modifiers === Qt.ControlModifier && cursorPosition > 0) {
                  moveCursorSelection(0)
                }
              }
            }''',
     'PolkitAgent: caret and selection keys for the masked field'),
    ('shell/plugins/polkit/PolkitAgent.qml',
     '''            HoverHandler {
              enabled: !passwordInput.readOnly
              cursorShape: Qt.IBeamCursor
            }
          }

          Text {
            textFormat: Text.PlainText''',
     '''            HoverHandler {
              enabled: !passwordInput.readOnly
              cursorShape: Qt.IBeamCursor
            }
          }

          MouseArea {
            anchors.fill: parent
            enabled: passwordField.masked && passwordInput.enabled && !passwordInput.readOnly
            cursorShape: Qt.IBeamCursor

            function positionAt(x) {
              var offset = (passwordField.mirrored ? width - x : x) + passwordField.scrollOffset
              var position = passwordField.dotWidth > 0 ? Math.round(offset / passwordField.dotWidth) : 0
              return Math.max(0, Math.min(passwordInput.length, position))
            }

            onPressed: function(mouse) {
              passwordInput.forceActiveFocus()
              var position = positionAt(mouse.x)
              if (mouse.modifiers & Qt.ShiftModifier) passwordInput.moveCursorSelection(position)
              else passwordInput.cursorPosition = position
            }

            onPositionChanged: function(mouse) {
              if (pressed) passwordInput.moveCursorSelection(positionAt(mouse.x))
            }
          }

          Text {
            textFormat: Text.PlainText''',
     'PolkitAgent: mouse selection in the masked field'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 162: %d file edits applied" % len(changed))
