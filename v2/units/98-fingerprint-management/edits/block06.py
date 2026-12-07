import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/fingerprint/EnrollView.qml"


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
    ('import QtQuick\nimport QtQuick.Shapes\nimport qs.Commons\nimport qs.Commons as Commons',
     'import QtQuick\nimport qs.Commons\nimport qs.Commons as Commons\nimport qs.Ui as Ui\nimport "EnrollmentModel.js" as Model',
     'EnrollView: imports (Ui + Model, no Shapes)'),
    ("""  readonly property string retryText: {
    switch (ctl.hint) {
    case "short": return Commons.I18n.t("fingerprint.retryShort")
    case "center": return Commons.I18n.t("fingerprint.retryCenter")
    case "lift": return Commons.I18n.t("fingerprint.retryLift")
    case "fast": return Commons.I18n.t("fingerprint.retryFast")
    case "nomatch": return Commons.I18n.t("fingerprint.retryNoMatch")
    case "again": return Commons.I18n.t("fingerprint.retryAgain")
    }
    return ""
  }""",
     '  readonly property string retryText: Model.retryText(ctl.hint, Commons.I18n)',
     'EnrollView: retryText from the model'),
    ("""  // Enter tries again after a failure. A finished run signs off by itself.
  Keys.onReturnPressed: if (view.ctl.phase === "failed") view.ctl.begin()
  Keys.onEnterPressed: if (view.ctl.phase === "failed") view.ctl.begin()""",
     """  // Enter follows the same recovery action as the button for a managed add.
  Keys.onReturnPressed: if (view.ctl.phase === "failed") view.ctl.resumeAfterFailure()
  Keys.onEnterPressed: if (view.ctl.phase === "failed") view.ctl.resumeAfterFailure()""",
     'EnrollView: Enter resumes after failure'),
    ('  Column {\n    anchors.centerIn: parent',
     '  Column {\n    id: stack\n    anchors.centerIn: parent',
     'EnrollView: stack id'),
    ('      width: Style.space(264)\n      height: width',
     '      width: backButton.visible ? Math.max(0, Math.min(whorl.implicitWidth, view.width - Style.space(32),\n                 view.height - statusLine.implicitHeight - backButton.implicitHeight - 2 * stack.spacing - Style.space(32)))\n             : whorl.implicitWidth\n      height: width',
     'EnrollView: stage shrinks for the back button'),
    ("""    Text {
      textFormat: Text.PlainText""",
     """    Text {
      id: statusLine
      textFormat: Text.PlainText""",
     'EnrollView: statusLine id'),
    ("""      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
    }
  }
}""",
     """      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
    }

    Ui.Button {
      id: backButton
      anchors.horizontalCenter: parent.horizontalCenter
      visible: view.ctl.phase === "failed" && !!view.ctl.managedReader
      text: Commons.I18n.t("fingerprint.backToSaved")
      foreground: "white"
      bordered: true
      focusable: true
      Accessible.role: Accessible.Button
      Accessible.name: text
      Accessible.onPressAction: clicked()
      onClicked: view.ctl.resumeAfterFailure()
    }
  }
}""",
     'EnrollView: back-to-saved button'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
# The whorl drawing itself moves to FingerprintArt.qml: replace the whole
# Item block (start marker to the transmission comment) with the shared
# component. Guarded: the span must hold the ridge table.
start_marker = "    Item {\n      id: whorl\n"
end_marker = "\n      // The transmission:"
if "FingerprintArt {" in text:
    print("EnrollView: whorl already FingerprintArt, skipping")
else:
    si = text.find(start_marker)
    ei = text.find(end_marker)
    if si == -1 or ei == -1 or ei <= si:
        _die("EnrollView whorl span markers not found (start %d, end %d)" % (si, ei))
    span = text[si:ei]
    if "readonly property var ridges:" not in span or "preferredRendererType: Shape.CurveRenderer" not in span:
        _die("EnrollView whorl span does not hold the ridge table, refusing to replace")
    art = """      FingerprintArt {
        id: whorl
        anchors.fill: parent
        tone: view.tone
        filled: view.ctl.phase === "failed" ? 1 : view.ctl.progress
      }"""
    text = text[:si] + art + text[ei:]
    applied += 1
for marker in ("FingerprintArt {", "Model.retryText", "resumeAfterFailure",
               "id: statusLine", "id: backButton"):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if "QtQuick.Shapes" in text:
    _die("EnrollView still imports QtQuick.Shapes after the rework")
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
