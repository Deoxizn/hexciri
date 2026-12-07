#!/usr/bin/env bash
# Hexciri fork patch 162: polkit Cancel pill + fingerprint setup reason
# (upstream #20559 5735046, #20972 3556346).
#
# What upstream does:
# - #20559: reveal a Cancel pill under the polkit card on mouse movement
#   (PointerMoveGate, hideCancel on submit/reset/new-flow, scrim click
#   reveals it, password field selects by mouse, I-beam cursor, typing
#   hides it, and the focus-stealing MouseArea over the field goes).
# - #20972: show only the reason on the fingerprint setup polkit prompt.
#   A polkit action for the enroll helper lets pkexec prompt with 'Set up
#   fingerprint authentication' instead of the truncated command line;
#   Enrollment.qml invokes the packaged helper path (falling back to a
#   polkit expect label when the policy is not installed); PolkitModel.js
#   fixes bare program matching when pkexec truncates inside the
#   executable name and translates the policy message through
#   fingerprint.authorize.
#
# Fork evaluation:
# - PORTED, adapted: PolkitAgent.qml whole (the fork's dialogVisible differs
#   from upstream's pre-image — no `dismissed` property — so the
#   onSubmittedChanged/pointerGate/hideCancel block anchors on the fork's
#   own dialogVisible line; the scrim MouseArea anchor is its multi-line
#   form, the card's own MouseArea is a one-liner). Enrollment.qml keeps
#   the fork's demo + reader (manage.py, patch 97) branches on the old
#   run.command path and uses the new policy-aware command only for the
#   normal enroll path; packagedHelper is /usr/share/hexciri/bin/ (bins
#   never live in /usr/bin in the fork) and the policy id is org.hexciri...
#   PolkitModel.js: the fork's file is a simplified 51-line version with
#   no matchesProgram, so the post-#20972 matchesProgram lands verbatim
#   and expectedLabel wires to it; the fingerprint-message translation is
#   added to the authorizationLabel stub (the key is present in shell.json).
# - SKIPPED: the policy file itself,
#   default/polkit/org.omarchy.setup-security-fingerprint-enroll.policy.
#   FORK_OUT default/polkit/ is not copied from upstream and nothing
#   installs it to /usr/share/polkit-1/actions/; the Enrollment.qml code
#   falls back to `hexciri.polkit expect` while it is missing, so the code
#   port works without it. Follow-up: one line in bin/hexciri-sync's root
#   pass (which installs $REPO/default/polkit/*.policy) plus the policy
#   file in the repo. Tests are skipped (no test/ dir in FORK_OUT).
#
# Standalone: bash v2/patches/162-polkit-cancel-pill.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "162-polkit-cancel-pill.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "162-polkit-cancel-pill.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %%s\n' "$rel" >>"$_patch_log"
}
# Replace a whole file from stdin; idempotent via content compare (a missing
# file is created). Used only where upstream rewrote the file end to end.
replace_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ] && cmp -s "$tmp" "$dest"; then
    printf '%%s: already present, skipping\n' "$rel" >>"$_patch_log"
    rm -f "$tmp"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: replaced %%s\n' "$rel" >>"$_patch_log"
}

step "Porting upstream edits (polkit-cancel-pill)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 162 python edit failed"; }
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
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q 'cancelRevealed' "$FORK_OUT/shell/plugins/polkit/PolkitAgent.qml" || die "PolkitAgent.qml lost cancelRevealed"
grep -q 'id: cancelPill' "$FORK_OUT/shell/plugins/polkit/PolkitAgent.qml" || die "PolkitAgent.qml lost the cancel pill"
grep -q 'packagedHelper' "$FORK_OUT/shell/plugins/panels/fingerprint/Enrollment.qml" || die "Enrollment.qml lost packagedHelper"
grep -q 'matchesProgram' "$FORK_OUT/shell/plugins/polkit/PolkitModel.js" || die "PolkitModel.js lost matchesProgram"
grep -q 'fingerprint.authorize' "$FORK_OUT/shell/plugins/polkit/PolkitModel.js" || die "PolkitModel.js lost the fingerprint message translation"
node --check "$FORK_OUT/shell/plugins/polkit/PolkitModel.js" || die "PolkitModel.js fails node --check"
printf 'polkit cancel pill patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 162: polkit Cancel pill + fingerprint setup reason (policy file skipped, needs hexciri-sync follow-up)"
