"""Stage 2 (#26189): greeter/lock isolation and handoff edits.

Splash.qml is edited directly in unit 181-boot-splash-dracut so the dracut
initramfs splash and desktop login screen stay in sync.
Preserves unit 180/207 fingerprint hint and unit 199 #19052/#26104 lock fixes.
"""
import sys
from pathlib import Path

fork_out = Path(sys.argv[1])
patched = []


def replace_once(rel: str, old: str, new: str, marker: str) -> None:
    p = fork_out / rel
    if not p.exists():
        sys.exit(f"233/block02: missing {rel}")
    s = p.read_text()
    if marker in s:
        return
    count = s.count(old)
    if count != 1:
        sys.exit(f"233/block02: {rel} anchor count={count} (want 1) for marker={marker!r}")
    p.write_text(s.replace(old, new, 1))
    patched.append(f"{rel}: {marker}")


# 1. default/splash/greeter: isolate compositor & Qt/Quickshell off session bus
replace_once(
    "default/splash/greeter",
    '# When a desktop ends behind someone else\'s, its console gets this login screen\n',
    '# The login screen is a standalone compositor + Quickshell overlay: keep\n'
    '# Hyprland from starting hyprland-session.target and keep Qt/Quickshell off the\n'
    '# user session bus so portals, at-spi, PipeWire and WirePlumber never start as\n'
    '# the greeter user and race with a logged-in desktop\'s audio/camera hardware.\n'
    'export HYPRLAND_NO_SD_NOTIFY=1 HYPRLAND_NO_SD_TARGET=1 HYPRLAND_NO_SD_VARS=1 HYPRLAND_NO_CRASHREPORTER=1\n'
    'export DBUS_SESSION_BUS_ADDRESS=disabled: GSETTINGS_BACKEND=memory QT_QPA_PLATFORMTHEME="" QT_NO_XDG_DESKTOP_PORTAL=1 NO_AT_BRIDGE=1 QT_ACCESSIBILITY=0\n'
    'export QS_DISABLE_FILE_WATCHER=1 QS_NO_RELOAD_POPUP=1 QS_DISABLE_CRASH_HANDLER=1\n\n'
    '# When a desktop ends behind someone else\'s, its console gets this login screen\n',
    'HYPRLAND_NO_SD_NOTIFY=1',
)

# 2. default/splash/ui/greeter.qml: keep field up with checking flag (no progress flash)
# Preserves unit 180/207 fingerprint hint, pending:null sentinel, authNote, fingerprintFlag!
replace_once(
    "default/splash/ui/greeter.qml",
    '  // password: the field. progress: while greetd checks it and starts the\n'
    '  // session.\n'
    '  property string phase: "password"\n'
    '  readonly property Password password: Password {\n'
    '    editable: root.phase === "password"\n'
    '  }\n'
    '  property real progress: 0\n',
    '  // Keep the password field up without a progress bar: authentication and\n'
    '  // session resume are fast enough that a bar would only flash briefly.\n'
    '  readonly property string phase: "password"\n'
    '  readonly property real progress: 0\n'
    '  property bool checking: false\n'
    '  readonly property Password password: Password {\n'
    '    editable: !root.checking\n'
    '  }\n',
    'property bool checking: false',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '  function submit() {\n'
    '    if (phase !== "password") return\n'
    '    pending = password.take()\n'
    '    phase = "progress"\n'
    '    fakeProgress.restart()\n',
    '  function submit() {\n'
    '    if (checking) return\n'
    '    pending = password.take()\n'
    '    checking = true\n',
    'if (checking) return',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '    onIsIdleChanged: if (isIdle && root.phase === "password") root.setDisplays("off")\n',
    '    onIsIdleChanged: if (isIdle && !root.checking) root.setDisplays("off")\n',
    'isIdle && !root.checking',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '    onTriggered: if (idle.isIdle && root.phase === "password") root.setDisplays("off")\n',
    '    onTriggered: if (idle.isIdle && !root.checking) root.setDisplays("off")\n',
    'idle.isIdle && !root.checking',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '  function refuse() {\n'
    '    pending = null\n'
    '    accepted = ""\n'
    '    authNote = ""\n'
    '    password.failed = true\n'
    '    phase = "password"\n'
    '    fakeProgress.stop()\n'
    '    progress = 0\n'
    '  }\n',
    '  function refuse() {\n'
    '    pending = null\n'
    '    accepted = ""\n'
    '    authNote = ""\n'
    '    password.revealed = false\n'
    '    password.revealHeld = false\n'
    '    password.failed = true\n'
    '    checking = false\n'
    '  }\n',
    'password.revealHeld = false',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '  NumberAnimation {\n'
    '    id: fakeProgress\n'
    '    target: root\n'
    '    property: "progress"\n'
    '    from: 0\n'
    '    to: 0.7\n'
    '    duration: 15000\n'
    '    easing.type: Easing.OutQuad\n'
    '  }\n\n',
    '',
    'id: fakeProgress',
) if 'id: fakeProgress' in (fork_out / "default/splash/ui/greeter.qml").read_text() else None

# 3. shell/plugins/lock/Service.qml: peopleFile handoff & background match
# Preserves unit 199 #19052/#26104, fingerprintLockGeneration, refreshLaptopClosed, OsdCard!
replace_once(
    "shell/plugins/lock/Service.qml",
    '  property bool lockRequested: false\n'
    '  property bool pendingSessionLock: false\n',
    '  property bool lockRequested: false\n'
    '  property bool pendingSessionLock: false\n'
    '  property bool peoplePresent: false\n'
    '  property bool loginScreenHandingOff: false\n'
    '  property bool loginScreenRevealArmed: false\n'
    '  property string loginScreenBackground: ""\n',
    'loginScreenHandingOff',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '    resetAuthenticationState()\n'
    '    fingerprintLockGeneration += 1\n'
    '    fingerprintChoiceChecked = false\n'
    '    lockRequested = true\n',
    '    resetAuthenticationState()\n'
    '    peopleFile.reload()\n'
    '    loginColorsFile.reload()\n'
    '    loginScreenHandingOff = peoplePresent\n'
    '    loginScreenRevealArmed = false\n'
    '    loginScreenRevealGuard.stop()\n'
    '    fingerprintLockGeneration += 1\n'
    '    fingerprintChoiceChecked = false\n'
    '    lockRequested = true\n',
    'peopleFile.reload()',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '    pendingSessionLockTimer.stop()\n'
    '    resetAuthenticationState()\n'
    '    idleBlankTimer.stop()\n',
    '    pendingSessionLockTimer.stop()\n'
    '    loginScreenRevealGuard.stop()\n'
    '    loginScreenRevealArmed = false\n'
    '    resetAuthenticationState()\n'
    '    idleBlankTimer.stop()\n',
    'loginScreenRevealGuard.stop()',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '  function armBlankTimer(delayMs) {\n',
    '  function revealInSessionLock() {\n'
    '    if (!loginScreenHandingOff) return\n'
    '    loginScreenHandingOff = false\n'
    '    loginScreenRevealArmed = false\n'
    '    loginScreenRevealGuard.stop()\n'
    '    if (loginScreen.running) loginScreen.stdinEnabled = false\n'
    '    startFingerprint()\n'
    '    armBlankTimer()\n'
    '  }\n\n'
    '  function armBlankTimer(delayMs) {\n',
    'function revealInSessionLock()',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '  // With several people on the computer the login screen covers a locked\n',
    '  // Track multi-user mode and the login screen\'s background color synchronously\n'
    '  // so the lock surface matches the greeter during handoff instead of flashing\n'
    '  // LockView. Watch /etc/hexciri as well because FileView cannot observe a file\n'
    '  // that did not exist at startup.\n'
    '  FileView {\n'
    '    id: peopleDirWatcher\n'
    '    path: "/etc/hexciri"\n'
    '    watchChanges: true\n'
    '    printErrors: false\n'
    '    onFileChanged: peopleFile.reload()\n'
    '  }\n\n'
    '  FileView {\n'
    '    id: peopleFile\n'
    '    path: "/etc/hexciri/people"\n'
    '    watchChanges: true\n'
    '    printErrors: false\n'
    '    blockLoading: true\n'
    '    blockAllReads: true\n'
    '    onLoaded: root.peoplePresent = true\n'
    '    onLoadFailed: root.peoplePresent = false\n'
    '    onFileChanged: reload()\n'
    '  }\n\n'
    '  FileView {\n'
    '    id: loginColorsFile\n'
    '    path: "/var/lib/hexciri/login/colors"\n'
    '    watchChanges: true\n'
    '    printErrors: false\n'
    '    blockLoading: true\n'
    '    blockAllReads: true\n'
    '    function parseBackground() {\n'
    '      const match = /^background=(#[0-9a-fA-F]{6})$/m.exec(text())\n'
    '      root.loginScreenBackground = match ? match[1] : ""\n'
    '    }\n'
    '    onLoaded: parseBackground()\n'
    '    onLoadFailed: root.loginScreenBackground = ""\n'
    '    onFileChanged: reload()\n'
    '  }\n\n'
    '  Timer {\n'
    '    id: loginScreenRevealGuard\n'
    '    interval: 1500\n'
    '    onTriggered: root.loginScreenRevealArmed = true\n'
    '  }\n\n'
    '  // With several people on the computer the login screen covers a locked\n',
    'id: peopleDirWatcher',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '      } else if (root.lockRequested) {\n'
    '        root.startFingerprint()\n'
    '        root.armBlankTimer()\n'
    '      }\n',
    '      } else if (root.lockRequested) {\n'
    '        root.loginScreenHandingOff = false\n'
    '        root.loginScreenRevealArmed = false\n'
    '        loginScreenRevealGuard.stop()\n'
    '        root.startFingerprint()\n'
    '        root.armBlankTimer()\n'
    '      }\n',
    'root.loginScreenHandingOff = false\n        root.loginScreenRevealArmed = false\n        loginScreenRevealGuard.stop()\n        root.startFingerprint()',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '        pendingSessionLockTimer.stop()\n'
    '        loginScreen.stdinEnabled = true\n',
    '        pendingSessionLockTimer.stop()\n'
    '        if (root.loginScreenHandingOff) loginScreenRevealGuard.restart()\n'
    '        loginScreen.stdinEnabled = true\n',
    'loginScreenRevealGuard.restart()',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '      if (!locked && root.lockRequested) {\n',
    '      if (!locked) {\n'
    '        root.loginScreenHandingOff = false\n'
    '        root.loginScreenRevealArmed = false\n'
    '        loginScreenRevealGuard.stop()\n'
    '      }\n\n'
    '      if (!locked && root.lockRequested) {\n',
    'if (!locked) {\n        root.loginScreenHandingOff = false',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '      color: Commons.Color.background\n\n'
    '      LockView {\n'
    '        id: lockView\n'
    '        anchors.fill: parent\n',
    '      color: root.loginScreenHandingOff && root.loginScreenBackground\n'
    '        ? root.loginScreenBackground\n'
    '        : Commons.Color.background\n\n'
    '      LockView {\n'
    '        id: lockView\n'
    '        anchors.fill: parent\n'
    '        visible: !root.loginScreenHandingOff\n',
    'visible: !root.loginScreenHandingOff',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '        inputEnabled: root.lockRequested\n'
    '        secure: sessionLock.secure\n'
    '        loadBackground: root.locked\n',
    '        inputEnabled: root.lockRequested && !root.loginScreenHandingOff\n'
    '        secure: sessionLock.secure\n'
    '        loadBackground: root.locked && !root.loginScreenHandingOff\n',
    'loadBackground: root.locked && !root.loginScreenHandingOff',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '      // Force a fresh Wayland/DRM frame commit on wake (recovers msm DPU\n',
    '      // If someone manually switches back to this console while the login\n'
    '      // screen is running elsewhere, input after the initial handoff reveals\n'
    '      // the in-session lock screen so they can unlock here.\n'
    '      Item {\n'
    '        id: handoffGuard\n'
    '        anchors.fill: parent\n'
    '        visible: root.loginScreenHandingOff\n'
    '        focus: visible\n'
    '        onVisibleChanged: {\n'
    '          handoffPointer.lastPos = Qt.point(NaN, NaN)\n'
    '          if (visible) Qt.callLater(function() { if (handoffGuard.visible) handoffGuard.forceActiveFocus() })\n'
    '        }\n'
    '        onActiveFocusChanged: {\n'
    '          if (!activeFocus && visible) Qt.callLater(function() { if (handoffGuard.visible) handoffGuard.forceActiveFocus() })\n'
    '        }\n\n'
    '        Keys.onPressed: function(event) {\n'
    '          if (!root.loginScreenRevealArmed) return\n'
    '          event.accepted = true\n'
    '          const hasModifier = !!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))\n'
    '          const typed = !hasModifier && event.text ? event.text.replace(/[\\x00-\\x1f\\x7f-\\x9f]/g, "") : ""\n'
    '          root.revealInSessionLock()\n'
    '          if (typed !== "") root.enteredPassword += typed\n'
    '        }\n\n'
    '        MouseArea {\n'
    '          id: handoffPointer\n'
    '          anchors.fill: parent\n'
    '          hoverEnabled: true\n'
    '          property point lastPos: Qt.point(NaN, NaN)\n'
    '          onPositionChanged: function(mouse) {\n'
    '            if (root.loginScreenRevealArmed && !isNaN(lastPos.x) && (mouse.x !== lastPos.x || mouse.y !== lastPos.y)) {\n'
    '              root.revealInSessionLock()\n'
    '            }\n'
    '            lastPos = Qt.point(mouse.x, mouse.y)\n'
    '          }\n'
    '          onClicked: if (root.loginScreenRevealArmed) root.revealInSessionLock()\n'
    '        }\n'
    '      }\n\n'
    '      // Force a fresh Wayland/DRM frame commit on wake (recovers msm DPU\n',
    'id: handoffGuard',
)

if patched:
    print("patched:", ", ".join(patched))
else:
    print("233/block02: already present, skipping")
