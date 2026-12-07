import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/fingerprint/Panel.qml"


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
    ('// status line. Summoning it registers the next free finger, running the whole',
     '// status line. Existing enrollments open the management view. First-time users\n// register the next free finger, running the whole',
     'Panel: managing comment'),
    ('  property bool opened: false\n',
     '  property bool opened: false\n  property bool managing: false\n',
     'Panel: managing property'),
    ("""    root.veil = 1
    root.opened = true
    enrollment.begin()""",
     """    root.veil = 1
    root.managing = false
    root.opened = true
    if (payload.manage === true) root.managing = true
    else enrollment.begin()""",
     'Panel: open honours {"manage":true}'),
    ("""  function close() {
    root.opened = false
    enrollment.cancel()""",
     """  function close() {
    root.opened = false
    root.managing = false
    enrollment.cancel()""",
     'Panel: close clears managing'),
    ("""  Enrollment {
    id: enrollment
    reason: Commons.I18n.t("fingerprint.authorize")""",
     """  Enrollment {
    id: enrollment
    onManagementRequested: root.managing = true
    reason: Commons.I18n.t("fingerprint.authorize")""",
     'Panel: enrollment routes to management'),
    ('      if (!root.opened || failureKind === "" || failureKind === "line") return',
     '      if (!root.opened || managedReader || failureKind === "" || failureKind === "line") return',
     'Panel: managed failures stay in the view'),
    ("""    visible: root.opened && enrollment.phase !== "idle" && enrollment.phase !== "auth\"""",
     """    visible: root.opened && (root.managing ? !(manager.item && manager.item.authorizing)
                                          : enrollment.phase !== "idle" && enrollment.phase !== "auth")""",
     'Panel: window shows for managing too'),
    ("""    onVisibleChanged: {
      if (visible) Qt.callLater(function() {
        if (root.opened && window.visible) view.transmit()
      })
    }""",
     """    onVisibleChanged: {
      if (visible) Qt.callLater(function() {
        if (!root.opened || !window.visible) return
        if (root.managing && manager.item) manager.item.forceActiveFocus()
        else if (!root.managing) view.transmit()
      })
    }""",
     'Panel: focus follows the mode'),
    ('        onClicked: if (!enrollment.busy) root.dismiss()',
     '        onClicked: if (!root.managing && !enrollment.busy) root.dismiss()',
     'Panel: no stray-click dismiss while managing'),
    ("""    }

    EnrollView {
      id: view
      anchors.fill: parent
      ctl: enrollment""",
     """    }

    Loader {
      id: manager
      focus: active
      onLoaded: if (window.visible) item.forceActiveFocus()
      anchors.fill: parent
      active: root.opened && root.managing
      sourceComponent: ManagementView {
        initialReader: enrollment.managedReader
        onCloseRequested: root.dismiss()
        onAddRequested: function(reader, finger) {
          root.managing = false
          enrollment.start(reader, finger)
        }
      }
    }

    EnrollView {
      id: view
      anchors.fill: parent
      visible: !root.managing
      ctl: enrollment""",
     'Panel: management loader + EnrollView hides while managing'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
for marker in ("property bool managing", "onManagementRequested",
               "id: manager", "visible: !root.managing",
               "payload.manage === true"):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
