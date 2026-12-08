import sys

path = sys.argv[1]
s = open(path).read()


def _die(msg):
    print("patch 180: " + msg, file=sys.stderr)
    sys.exit(1)


def edit(label, old, new, marker):
    global s
    # Idempotent (patch 178 pattern): if the marker (a string only the new
    # text has) is already present and the old text is gone, skip it.
    if marker in s and old not in s:
        print("%s: already present, skipping" % label)
        return False
    if s.count(old) != 1:
        _die("%s anchor not found exactly once in %s (count %d)" % (label, path, s.count(old)))
    s = s.replace(old, new, 1)
    print("patched: %s" % label)
    return True


# G1. Pending sentinel null ("" is a real submission now), the PAM note,
# the fingerprint flag, and the message line Splash.qml already draws.
edit("greeter pending sentinel + fingerprint hint",
     """  // password: the field. progress: while greetd checks it and starts the
  // session.
  property string phase: "password"
  readonly property Password password: Password {
    editable: root.phase === "password"
  }
  property real progress: 0
  property string pending: ""
""",
     """  // password: the field. progress: while greetd checks it and starts the
  // session.
  property string phase: "password"
  readonly property Password password: Password {
    editable: root.phase === "password"
  }
  property real progress: 0
  // The submitted password, null while none is in flight: null is the
  // sentinel, because an empty string is a real submission (an empty
  // password is the fingerprint attempt: PAM tries the reader after
  // pam_unix fails on it).
  property var pending: null
  // PAM's last info message while an attempt runs (pam_fprintd's "place
  // your finger" note, retry notes), shown under the field; empty when
  // nothing is running.
  property string authNote: ""
  // Whether a fingerprint reader with enrolled prints was seen at
  // install/update time (/var/lib/hexciri/login/fingerprint, written by
  // install.sh). Only the hint reads it; the PAM gate in hexciri-login
  // is the live check, so a stale flag only hides or shows the hint.
  readonly property bool fingerprintAvailable: fingerprintFlag.text().trim() === "fingerprint"
  // The line under the field or the progress bar: the PAM note while an
  // attempt runs, else the fingerprint hint while the field is up.
  // Splash.qml already draws shell.message there.
  readonly property string message: authNote !== "" ? authNote
    : (fingerprintAvailable && phase === "password"
      ? "Press Enter on an empty password to use the fingerprint reader" : "")
""",
     "property var pending: null")

# G2. The flag file reader (same FileView shape SplashColors.qml uses).
# The anchor runs through the following function line, so the old text is
# gone after the first run: a pure insertion after pointerOn would match
# again and duplicate the FileView on every re-run.
edit("greeter fingerprint flag FileView",
     """  Process {
    id: pointerOn
    command: ["hyprctl", "eval", "hl.config({ cursor = { invisible = false } })"]
  }

  function refuse() {
""",
     """  Process {
    id: pointerOn
    command: ["hyprctl", "eval", "hl.config({ cursor = { invisible = false } })"]
  }

  FileView {
    id: fingerprintFlag
    path: "/var/lib/hexciri/login/fingerprint"
    blockLoading: true
    printErrors: false
  }

  function refuse() {
""",
     'path: "/var/lib/hexciri/login/fingerprint"')

# G3. Dismiss clears a stale PAM note with the field.
edit("greeter dismiss clears authNote",
     """  function dismiss() {
    password.clear()
  }
""",
     """  function dismiss() {
    password.clear()
    authNote = ""
  }
""",
     'password.clear()\n    authNote = ""')

# G4. Refuse resets the sentinel and the note, so the hint comes back.
edit("greeter refuse resets pending + authNote",
     """  function refuse() {
    pending = ""
    password.failed = true
    phase = "password"
    fakeProgress.stop()
    progress = 0
  }
""",
     """  function refuse() {
    pending = null
    authNote = ""
    password.failed = true
    phase = "password"
    fakeProgress.stop()
    progress = 0
  }
""",
     'pending = null\n    authNote = ""')

# G5. Answer PAM's messages: info text is shown, password prompts are
# answered with the submission, and anything asked after that gets an
# empty answer (pam_fprintd's own prompt, which it ignores while it waits
# for a finger; a real second password prompt fails cleanly on it).
edit("greeter onAuthMessage shows PAM notes + empty fallback",
     """    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (!responseRequired) return
      // PAM asks for the password once. Anything it asks after that (a new
      // password for an expired one, say) has no answer here.
      if (root.pending === "") {
        Greetd.cancelSession()
        root.refuse()
        return
      }
      Greetd.respond(root.pending)
      root.pending = ""
    }
""",
     """    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (!responseRequired) {
        // PAM info/error text while an attempt runs: pam_fprintd's
        // "place your finger" note and retry notes, faillock notes.
        root.authNote = message
        return
      }
      // PAM asks for the password. Anything it asks after the submitted
      // one gets an empty answer: pam_fprintd's own prompt ignores it
      // and waits for a finger, and a real second password prompt fails
      // cleanly on it.
      if (root.pending === null) {
        Greetd.respond("")
        return
      }
      Greetd.respond(root.pending)
      root.pending = null
    }
""",
     'Greetd.respond("")')

open(path, "w").write(s)
print("patch 180: greeter.qml edits applied")
