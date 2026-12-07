import sys

fork = sys.argv[1]
view = fork + "/shell/plugins/lock/LockView.qml"

# U+F030C keyboard glyph, written from the codepoint, never retyped.
KBD_GLYPH = chr(0xF030C)

PROPS_ANCHOR = "  property int failedAttempts: 0\n"
PROPS_NEW = ("  property int failedAttempts: 0\n"
             "  property string keyboardLayout: \"\"\n"
             "  property bool multipleKeyboardLayouts: false\n")

NOTICE_COMMENT = "    // The crossed-out icon has no meaning to a user who has never seen it — it\n"
INDICATOR = ("    // The layout a masked password is going in, for a seat that has more than\n"
             "    // one: their digits and letters differ, and a guess reads as a wrong password.\n"
             "    Text {\n"
             "      id: keyboardLayoutIndicator\n"
             "      objectName: \"keyboardLayoutIndicator\"\n"
             "      textFormat: Text.PlainText\n"
             "      anchors.top: inputField.bottom\n"
             "      anchors.topMargin: 18\n"
             "      anchors.horizontalCenter: inputField.horizontalCenter\n"
             "      visible: root.multipleKeyboardLayouts && root.keyboardLayout.length > 0\n"
             "      text: \"" + KBD_GLYPH + "  \" + root.keyboardLayout\n"
             "      color: Commons.Color.lock.placeholder\n"
             "      font.family: Style.font.family\n"
             "      font.pixelSize: Style.font.heading\n"
             "      horizontalAlignment: Text.AlignHCenter\n"
             "    }\n"
             "\n")

NOTICE_OLD = ("      anchors.top: inputField.bottom\n"
              "      anchors.topMargin: 18\n"
              "      anchors.horizontalCenter: inputField.horizontalCenter\n"
              "      visible: root.fingerprintConfigured && root.fingerprintUnavailable\n")
NOTICE_NEW = ("      anchors.top: keyboardLayoutIndicator.visible ? keyboardLayoutIndicator.bottom : inputField.bottom\n"
              "      anchors.topMargin: keyboardLayoutIndicator.visible ? 8 : 18\n"
              "      anchors.horizontalCenter: inputField.horizontalCenter\n"
              "      visible: root.fingerprintConfigured && root.fingerprintUnavailable\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(view) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: LockView.qml not in fork output, lock label skipped")
    sys.exit(0)

if "keyboardLayoutIndicator" in raw:
    print("LockView.qml keyboard layout label already present, skipping")
else:
    if raw.count(PROPS_ANCHOR) != 1:
        _die('LockView.qml anchor "property int failedAttempts: 0" occurs %d times, want exactly 1' % raw.count(PROPS_ANCHOR))
    if raw.count(NOTICE_COMMENT) != 1:
        _die('LockView.qml fingerprint-notice comment occurs %d times, want exactly 1' % raw.count(NOTICE_COMMENT))
    if raw.count(NOTICE_OLD) != 1:
        _die('LockView.qml fingerprint-notice anchor occurs %d times, want exactly 1' % raw.count(NOTICE_OLD))
    raw = raw.replace(PROPS_ANCHOR, PROPS_NEW, 1)
    raw = raw.replace(NOTICE_COMMENT, INDICATOR + NOTICE_COMMENT, 1)
    raw = raw.replace(NOTICE_OLD, NOTICE_NEW, 1)
    with open(view, "w") as f:
        f.write(raw)
    print("patched: LockView.qml keyboard layout label added")

with open(view) as f:
    raw = f.read()
for needle in ("property string keyboardLayout: \"\"",
               "property bool multipleKeyboardLayouts: false",
               "id: keyboardLayoutIndicator",
               "anchors.top: keyboardLayoutIndicator.visible ? keyboardLayoutIndicator.bottom : inputField.bottom"):
    if raw.count(needle) != 1:
        _die('patched LockView.qml lacks %r exactly once (%d)' % (needle, raw.count(needle)))
print("LockView.qml edit verified (properties + indicator + notice re-anchor present once)")
