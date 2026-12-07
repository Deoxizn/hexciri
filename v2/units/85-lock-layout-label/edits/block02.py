import sys

fork = sys.argv[1]
service = fork + "/shell/plugins/lock/Service.qml"

IMPORTS_OLD = ("import QtQuick\n"
               "import Quickshell\n"
               "import Quickshell.Io\n"
               "import Quickshell.Services.Pam\n"
               "import Quickshell.Wayland\n"
               "import qs.Commons\n"
               "import qs.Commons as Commons\n"
               "import \"FingerprintModel.js\" as FingerprintModel\n")
IMPORTS_NEW = ("import QtQuick\n"
               "import Quickshell\n"
               "import Quickshell.Hyprland\n"
               "import Quickshell.Io\n"
               "import Quickshell.Services.Pam\n"
               "import Quickshell.Wayland\n"
               "import qs.Commons\n"
               "import qs.Commons as Commons\n"
               "import \"FingerprintModel.js\" as FingerprintModel\n"
               "import \"KeyboardLayoutModel.js\" as KeyboardLayoutModel\n")

PROPS_OLD = "  property int backgroundVersion: 0\n"
PROPS_NEW = ("  property int backgroundVersion: 0\n"
             "  // The layout being typed in, shown under the field when there is more than one.\n"
             "  property string keyboardLayout: \"\"\n"
             "  property bool multipleKeyboardLayouts: false\n"
             "  property string switchedKeyboardName: \"\"\n"
             "  property bool keyboardLayoutRefreshPending: false\n")

REFRESH_FN_OLD = ("  function refreshFingerprintStatus() {\n"
                  "    if (!fingerprintCheckProc.running) fingerprintCheckProc.running = true\n"
                  "  }\n")
REFRESH_FN_NEW = REFRESH_FN_OLD + ("\n"
                "  // Read only while the lock is up: an idle shell starts no processes.\n"
                "  function refreshKeyboardLayout() {\n"
                "    if (keyboardLayoutProc.running) {\n"
                "      keyboardLayoutRefreshPending = true\n"
                "      return\n"
                "    }\n"
                "\n"
                "    keyboardLayoutRefreshPending = false\n"
                "    keyboardLayoutProc.running = true\n"
                "  }\n"
                "\n"
                "  // A keyboard named by a switch before this opening may have moved since,\n"
                "  // unseen while unlocked, so each opening starts from a fresh reading.\n"
                "  function readKeyboardLayoutAfresh() {\n"
                "    switchedKeyboardName = \"\"\n"
                "    refreshKeyboardLayout()\n"
                "  }\n")

LOCK_CALL_OLD = ("    Qt.callLater(function() {\n"
                 "      root.refreshBackground()\n"
                 "      root.refreshFingerprintStatus()\n"
                 "    })\n")
LOCK_CALL_NEW = ("    Qt.callLater(function() {\n"
                 "      root.refreshBackground()\n"
                 "      root.refreshFingerprintStatus()\n"
                 "      root.readKeyboardLayoutAfresh()\n"
                 "    })\n")

EVENTS_NEW = ("  // A switch on the lock screen raises activelayout, naming the keyboard that\n"
              "  // switched, and that is the keyboard being typed on. hexciri-system-lock\n"
              "  // resets the seat to its first layout just after the lock, which lands here too.\n"
              "  Connections {\n"
              "    target: Hyprland\n"
              "    enabled: root.locked || root.previewVisible\n"
              "    function onRawEvent(event) {\n"
              "      if (!event || !event.name) return\n"
              "      const name = String(event.name)\n"
              "      if (name === \"activelayout\") {\n"
              "        const named = KeyboardLayoutModel.eventKeyboardName(event)\n"
              "        if (named) root.switchedKeyboardName = named\n"
              "      }\n"
              "      if (name.indexOf(\"activelayout\") !== -1 || name === \"configreloaded\") root.refreshKeyboardLayout()\n"
              "    }\n"
              "  }\n"
              "\n"
              "  // Hyprland raises no event when a keyboard is plugged in or unplugged, and the\n"
              "  // one the label names may be the one that left.\n"
              "  Connections {\n"
              "    target: InputDevices\n"
              "    enabled: root.locked || root.previewVisible\n"
              "    function onChanged() { root.refreshKeyboardLayout() }\n"
              "  }\n"
              "\n"
              "  Process {\n"
              "    id: keyboardLayoutProc\n"
              "    command: [\"hyprctl\", \"-j\", \"devices\"]\n"
              "    onRunningChanged: if (!running && root.keyboardLayoutRefreshPending) root.refreshKeyboardLayout()\n"
              "    stdout: StdioCollector {\n"
              "      waitForEnd: true\n"
              "      onStreamFinished: {\n"
              "        let keyboards\n"
              "        try {\n"
              "          keyboards = JSON.parse(text || \"{}\").keyboards\n"
              "        } catch (e) {\n"
              "          return\n"
              "        }\n"
              "        const layout = KeyboardLayoutModel.activeLayout(keyboards, root.switchedKeyboardName)\n"
              "        root.keyboardLayout = layout.name\n"
              "        root.multipleKeyboardLayouts = layout.multiple\n"
              "      }\n"
              "    }\n"
              "  }\n"
              "\n")

SESSION_LOCK_ANCHOR = "  WlSessionLock {\n"

BIND_LOCK_OLD = ("        failedAttempts: root.failedAttempts\n"
                 "        inputEnabled: root.lockRequested\n")
BIND_LOCK_NEW = ("        failedAttempts: root.failedAttempts\n"
                 "        keyboardLayout: root.keyboardLayout\n"
                 "        multipleKeyboardLayouts: root.multipleKeyboardLayouts\n"
                 "        inputEnabled: root.lockRequested\n")
BIND_PREVIEW_OLD = ("      failedAttempts: 0\n"
                    "      inputEnabled: false\n")
BIND_PREVIEW_NEW = ("      failedAttempts: 0\n"
                    "      keyboardLayout: root.keyboardLayout\n"
                    "      multipleKeyboardLayouts: root.multipleKeyboardLayouts\n"
                    "      inputEnabled: false\n")

PREVIEW_FN_OLD = ("    function preview(): string {\n"
                  "      root.refreshBackground()\n"
                  "      root.refreshFingerprintStatus()\n"
                  "      root.previewVisible = true\n")
PREVIEW_FN_NEW = ("    function preview(): string {\n"
                  "      root.refreshBackground()\n"
                  "      root.refreshFingerprintStatus()\n"
                  "      root.readKeyboardLayoutAfresh()\n"
                  "      root.previewVisible = true\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(service) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: Service.qml not in fork output, lock service wiring skipped")
    sys.exit(0)

if "keyboardLayoutProc" in raw:
    print("Service.qml keyboard layout wiring already present, skipping")
else:
    for name, anchor in (("imports", IMPORTS_OLD), ("properties", PROPS_OLD),
                         ("refreshFingerprintStatus", REFRESH_FN_OLD),
                         ("lock-request Qt.callLater", LOCK_CALL_OLD),
                         ("WlSessionLock", SESSION_LOCK_ANCHOR),
                         ("lock LockView binding", BIND_LOCK_OLD),
                         ("preview LockView binding", BIND_PREVIEW_OLD),
                         ("preview()", PREVIEW_FN_OLD)):
        if raw.count(anchor) != 1:
            _die('Service.qml anchor %s occurs %d times, want exactly 1' % (name, raw.count(anchor)))
    raw = raw.replace(IMPORTS_OLD, IMPORTS_NEW, 1)
    raw = raw.replace(PROPS_OLD, PROPS_NEW, 1)
    raw = raw.replace(REFRESH_FN_OLD, REFRESH_FN_NEW, 1)
    raw = raw.replace(LOCK_CALL_OLD, LOCK_CALL_NEW, 1)
    raw = raw.replace(SESSION_LOCK_ANCHOR, EVENTS_NEW + SESSION_LOCK_ANCHOR, 1)
    raw = raw.replace(BIND_LOCK_OLD, BIND_LOCK_NEW, 1)
    raw = raw.replace(BIND_PREVIEW_OLD, BIND_PREVIEW_NEW, 1)
    raw = raw.replace(PREVIEW_FN_OLD, PREVIEW_FN_NEW, 1)
    with open(service, "w") as f:
        f.write(raw)
    print("patched: Service.qml keyboard layout wiring added")

with open(service) as f:
    raw = f.read()
for needle in ("import Quickshell.Hyprland",
               "import \"KeyboardLayoutModel.js\" as KeyboardLayoutModel",
               "property string keyboardLayout: \"\"",
               "property bool multipleKeyboardLayouts: false",
               "property string switchedKeyboardName: \"\"",
               "property bool keyboardLayoutRefreshPending: false",
               "function refreshKeyboardLayout()",
               "function readKeyboardLayoutAfresh()",
               "id: keyboardLayoutProc",
               "keyboardLayout: root.keyboardLayout"):
    if raw.count(needle) < 1:
        _die('patched Service.qml lacks %r' % needle)
if raw.count("keyboardLayout: root.keyboardLayout") != 2:
    _die('patched Service.qml has %d LockView keyboardLayout bindings, want 2' % raw.count("keyboardLayout: root.keyboardLayout"))
print("Service.qml edit verified (imports + properties + refresh + events + both bindings + preview)")
