import sys

root = sys.argv[1]
fp = root + "/shell/plugins/polkit/PolkitAgent.qml"
changed = 0


def edit(old, new, label):
    global changed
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


edit('''  property bool laptopClosed: false
  property int shakeOffset: 0

  // The encrypted drive being asked for (hexciri-drive-unlock), not polkit:
''',
     '''  property bool laptopClosed: false
  property int shakeOffset: 0
  // Hyprland has no Caps Lock signal, so read it when the card opens and after
  // each Caps Lock release. Hyprland keeps the lock per keyboard: track which
  // one changed so an idle keyboard left locked cannot keep the warning on.
  property bool capsLockOn: false
  property var capsLockSeen: ({})
  property string capsLockKeyboard: ""
  property bool capsLockRefreshPending: false

  // The encrypted drive being asked for (hexciri-drive-unlock), not polkit:
''',
     'PolkitAgent: caps lock properties')

edit('  onSubmittedChanged: if (submitted) hideCancel()\n\n  PointerMoveGate {\n',
     '  onSubmittedChanged: if (submitted) hideCancel()\n  onDialogVisibleChanged: if (dialogVisible) refreshCapsLock()\n\n  PointerMoveGate {\n',
     'PolkitAgent: refresh caps lock on open')

edit('  readonly property bool fingerprintMode: fingerprintConfigured && !laptopClosed && dialogVisible && !responseRequired && !submitted && !errorFlash\n  readonly property int cardHeight:',
     '  readonly property bool fingerprintMode: fingerprintConfigured && !laptopClosed && dialogVisible && !responseRequired && !submitted && !errorFlash\n  readonly property bool showCapsLock: capsLockOn && dialogVisible && !fingerprintMode && !submitted\n  readonly property real capsLockReserve: showCapsLock ? Math.round(capsLockIcon.implicitWidth + Style.space(12)) : 0\n  readonly property int cardHeight:',
     'PolkitAgent: showCapsLock and reserve')

edit('''  function beginDrive(device, label) {
    resetSnapshot()
    driveDevice = device
    driveLabel = label
    currentLabel = I18n.t("polkit.unlockDrive").replace("%1", label)
    responseRequired = true
    Qt.callLater(refocus)
  }

  function driveChecked(device, exitCode, error) {
''',
     r'''  function beginDrive(device, label) {
    resetSnapshot()
    driveDevice = device
    driveLabel = label
    currentLabel = I18n.t("polkit.unlockDrive").replace("%1", label)
    responseRequired = true
    Qt.callLater(refocus)
  }

  function refreshCapsLock() {
    if (capsLockProcess.running) capsLockRefreshPending = true
    else capsLockProcess.running = true
  }

  function applyCapsLock(text) {
    var devices
    try {
      devices = JSON.parse(String(text || ""))
    } catch (error) {
      return
    }
    // Hyprland lists power buttons and input-method virtual keyboards as
    // keyboards too; their stale lock is not the one the user is typing on.
    var keyboards = (devices && Array.isArray(devices.keyboards) ? devices.keyboards : [])
      .filter(function(keyboard) {
        return !!keyboard && !/^(hl-virtual-keyboard|power-button|sleep-button|lid-switch|video-bus)|(-wmi-hotkeys|-wireless-radio-control)(-\d+)?$/.test(String(keyboard.name || ""))
      })

    // Hyprland keeps Caps Lock per keyboard, and a keyboard nobody types on
    // can keep an old state forever. A Caps Lock press moves only the keyboard
    // it was pressed on, so remember that one. Without a change, keep it if
    // present; otherwise show any locked keyboard until a press picks the
    // active one, so a lock already on cannot stay hidden.
    var seen = capsLockSeen
    var changed = keyboards.filter(function(keyboard) {
      // A keyboard first seen already locked counts too, so plugging one in
      // with Caps Lock on does not hide behind the remembered keyboard.
      return (seen[keyboard.name] === undefined && !!keyboard.capsLock) ||
        (seen[keyboard.name] !== undefined && seen[keyboard.name] !== !!keyboard.capsLock)
    })
    var keyboard = changed.find(function(keyboard) { return !!keyboard.capsLock }) || changed[0]
    if (keyboard) {
      capsLockKeyboard = keyboard.name
    } else {
      keyboard = keyboards.find(function(keyboard) { return keyboard.name === capsLockKeyboard }) ||
        keyboards.find(function(keyboard) { return !!keyboard.main }) ||
        keyboards.find(function(keyboard) { return !!keyboard.capsLock }) ||
        keyboards[0]
      capsLockKeyboard = keyboard ? keyboard.name : ""
    }

    var next = {}
    keyboards.forEach(function(keyboard) { next[keyboard.name] = !!keyboard.capsLock })
    capsLockSeen = next

    capsLockOn = !!keyboard && !!keyboard.capsLock
  }

  function driveChecked(device, exitCode, error) {
''',
     'PolkitAgent: read Hyprland keyboard caps lock state')

edit('''  Process {
    id: laptopClosedProc
    command: ["bash", "-c", "hexciri-hw-laptop-closed && echo closed || echo open"]
    stdout: StdioCollector { id: laptopClosedOut; waitForEnd: true }
    onExited: root.laptopClosed = String(laptopClosedOut.text || "").trim() === "closed"
  }

  // The password goes over stdin, never argv, and closing stdin ends it.
''',
     '''  Process {
    id: laptopClosedProc
    command: ["bash", "-c", "hexciri-hw-laptop-closed && echo closed || echo open"]
    stdout: StdioCollector { id: laptopClosedOut; waitForEnd: true }
    onExited: root.laptopClosed = String(laptopClosedOut.text || "").trim() === "closed"
  }

  Process {
    id: capsLockProcess
    command: ["hyprctl", "devices", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyCapsLock(text)
    }
    onExited: {
      if (!root.capsLockRefreshPending) return
      root.capsLockRefreshPending = false
      root.refreshCapsLock()
    }
  }

  // The password goes over stdin, never argv, and closing stdin ends it.
''',
     'PolkitAgent: caps lock probe process')

edit('''          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.responseRequired) root.submitResponse()
            event.accepted = true
          }
        }
      }

      // Fingerprint mode shows just the sensor icon, centered and alone \\u2014 no
''',
     '''          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.responseRequired) root.submitResponse()
            event.accepted = true
          }
        }
        // XKB toggles Caps Lock on release, so read the state once it is up.
        Keys.onReleased: function(event) {
          if (event.key === Qt.Key_CapsLock) root.refreshCapsLock()
        }
      }

      // Fingerprint mode shows just the sensor icon, centered and alone \\u2014 no
''',
     'PolkitAgent: refresh caps lock on key catcher release')

edit('''          TextInput {
            id: passwordInput
            anchors.fill: parent
            horizontalAlignment: passwordField.masked ? TextInput.AlignLeft : undefined
''',
     '''          TextInput {
            id: passwordInput
            anchors.fill: parent
            anchors.rightMargin: root.capsLockReserve
            horizontalAlignment: passwordField.masked ? TextInput.AlignLeft : undefined
''',
     'PolkitAgent: password input reserves caps lock icon width')

edit('''                } else if (key === Qt.Key_Backspace && modifiers === Qt.ControlModifier && cursorPosition > 0) {
                  moveCursorSelection(0)
                }
              }
            }

            HoverHandler {
''',
     '''                } else if (key === Qt.Key_Backspace && modifiers === Qt.ControlModifier && cursorPosition > 0) {
                  moveCursorSelection(0)
                }
              }
            }
            // XKB toggles Caps Lock on release, so read the state once it is up.
            Keys.onReleased: function(event) {
              if (event.key === Qt.Key_CapsLock) root.refreshCapsLock()
            }

            HoverHandler {
''',
     'PolkitAgent: refresh caps lock on password input release')

edit('''          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.errorFlash ? I18n.t("polkit.wrong") : (root.submitted ? I18n.t("polkit.checking") : I18n.t("polkit.enterPassword"))
''',
     '''          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.rightMargin: root.capsLockReserve
            anchors.verticalCenter: parent.verticalCenter
            text: root.errorFlash ? I18n.t("polkit.wrong") : (root.submitted ? I18n.t("polkit.checking") : I18n.t("polkit.enterPassword"))
''',
     'PolkitAgent: placeholder reserves caps lock icon width')

edit('''            elide: Text.ElideRight
            visible: passwordInput.text.length === 0
          }

          Rectangle {
''',
     '''            elide: Text.ElideRight
            visible: passwordInput.text.length === 0
          }

          // Same Caps Lock icon as the lock screen, pinned inside the field's
          // right edge so it stays visible while typing. Text and placeholder
          // reserve its width so they never run under it.
          Text {
            id: capsLockIcon
            objectName: "capsLockIndicator"
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.showCapsLock
            text: "󰘲"
            color: Commons.Color.polkit.textError
            font.family: root.fontFamily
            font.pixelSize: Style.font.iconLarge
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }

          Rectangle {
''',
     'PolkitAgent: caps lock indicator in password field')

print("polkit caps lock warning: %d edits applied" % changed)
