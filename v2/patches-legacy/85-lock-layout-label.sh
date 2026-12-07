#!/bin/bash
# Hexciri fork patch 85: show the active keyboard layout on the lock screen
# (upstream PR #20347, open, kruxik).
#
# What it does, per file (upstream, verbatim except the renames noted below):
#   * shell/plugins/lock/KeyboardLayoutModel.js (new): picks the keyboard
#     being typed on from `hyprctl -j devices` keyboards. Skips power
#     buttons, lid switches, sleep buttons, video-bus and vendor WMI
#     hotkey/wireless blocks, and the fcitx5 virtual keyboard; prefers the
#     keyboard a switch event named, then the furthest-advanced one.
#     Mirrors the bar's KeyboardLayoutModel.js instead of importing it,
#     because a cloned lock copies only its own directory.
#   * shell/plugins/lock/LockView.qml: a layout label under the password
#     field (keyboard glyph + active keymap, e.g. "Czech (QWERTY)"), shown
#     only when more than one layout is configured. The
#     fingerprint-unavailable notice moves below it when both show.
#   * shell/plugins/lock/Service.qml: reads `hyprctl -j devices` once when
#     the lock or its preview opens, then follows Hyprland's activelayout
#     events and keyboard plug/unplug (InputDevices.changed) while the
#     lock is up. Each opening clears the keyboard named by an earlier
#     switch, so the fresh reading is not overridden. Nothing runs while
#     the session is unlocked.
#
# Adaptation notes (vs upstream verbatim):
#   * Comment rename only: "omarchy-system-lock" -> "hexciri-system-lock"
#     (the fork's binary; it resets the seat to its first layout just
#     after the lock, which lands here as an activelayout event).
#   * No test-file edits: test/shell.d/keyboard-layout-test.sh and the
#     lock-fingerprint-indicator fixture are NOT in FORK_OUT (fork-shell
#     extracts only listed subsets; test/ is not one), and no existing
#     patch touches tests. The upstream assertions were re-run by hand
#     against the patched files in sim (node harness); see the README
#     section.
#   * The glyph in the label is U+F030C (keyboard), written from the
#     codepoint, never retyped as a literal.
#
# Standalone: bash v2/patches/85-lock-layout-label.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Syntax check note: the edited files are QML/JS, not bash, so the
# end-of-patch check is node --check (KeyboardLayoutModel.js) and
# qmllint when present (warning-only: it cannot resolve the qs.*
# imports outside the running shell). bash -n would fail on them by
# construction and is deliberately not used here.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "85-lock-layout-label.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "85-lock-layout-label.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. New KeyboardLayoutModel.js in the lock plugin ---
step "Adding lock-screen KeyboardLayoutModel.js"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 85 KeyboardLayoutModel.js failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/lock/KeyboardLayoutModel.js"

NEW_FILE = r'''// The keyboard layout the lock screen names under the password field. Someone
// who switches between layouts (English and Czech, say) cannot see what a
// masked password is being typed in, and the layouts disagree on the digits and
// letters a password is likely to hold, so a wrong guess reads as a wrong
// password. A seat with a single layout gets nothing: there is no other layout
// to have typed in by mistake.
//
// Mirrors the keyboard selection in plugins/bar/widgets/KeyboardLayoutModel.js.
// The lock keeps its own copy because a cloned lock is copied without the bar.

// Hyprland reports more than keyboards as keyboards: the virtual keyboard fcitx5
// injects through keeps a layout of its own, and power buttons, lid switches,
// and vendor hotkey blocks carry the seat's list without anyone typing on them.
var UNTYPED_KEYBOARDS = /^(hl-virtual-keyboard|power-button|sleep-button|lid-switch|video-bus)|(-wmi-hotkeys|-wireless-radio-control)(-\d+)?$/

function isTypedKeyboard(name) {
  return !UNTYPED_KEYBOARDS.test(String(name || ""))
}

// The keyboard an activelayout event names, or "" for one nobody types on.
function eventKeyboardName(event) {
  var parts

  try {
    if (event && event.parse) parts = event.parse(2)
  } catch (error) {
  }

  if (!parts) parts = String(event && event.data ? event.data : "").split(",")

  var name = String(parts[0] || "")
  return isTypedKeyboard(name) ? name : ""
}

function layoutIndex(keyboard) {
  return (keyboard && keyboard.active_layout_index) || 0
}

// Reads `hyprctl -j devices` keyboards. Only the keyboard being typed on
// advances through the list, so the one a switch named wins, then the
// furthest-advanced. `multiple` is false for a single layout, which hides it.
function activeLayout(keyboards, namedByEvent) {
  var typed = (Array.isArray(keyboards) ? keyboards : []).filter(function (keyboard) {
    return keyboard && isTypedKeyboard(keyboard.name)
  })

  var keyboard = typed.find(function (candidate) {
    return namedByEvent && candidate.name === namedByEvent
  }) || typed.reduce(function (furthest, candidate) {
    return layoutIndex(candidate) > layoutIndex(furthest) ? candidate : furthest
  }, typed[0])

  if (!keyboard || !keyboard.active_keymap) return { name: "", multiple: false }

  return {
    name: String(keyboard.active_keymap),
    multiple: String(keyboard.layout || "").indexOf(",") !== -1
  }
}

if (typeof module !== "undefined") {
  module.exports = {
    activeLayout: activeLayout,
    eventKeyboardName: eventKeyboardName,
    isTypedKeyboard: isTypedKeyboard
  }
}
'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target) as f:
        existing = f.read()
    if existing == NEW_FILE:
        print("lock KeyboardLayoutModel.js already present, skipping")
    else:
        _die("lock KeyboardLayoutModel.js already exists with different content, refusing to overwrite")
except FileNotFoundError:
    with open(target, "w") as f:
        f.write(NEW_FILE)
    print("patched: lock KeyboardLayoutModel.js added")

with open(target) as f:
    raw = f.read()
if raw != NEW_FILE:
    _die("lock KeyboardLayoutModel.js on disk does not match the expected content")
print("lock KeyboardLayoutModel.js verified (matches upstream PR #20347 verbatim)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. LockView.qml: properties + indicator label + notice re-anchor ---
step "Adding keyboard layout label to LockView.qml"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 85 LockView.qml edit failed"; }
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
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. Service.qml: imports, properties, refresh, events, bindings ---
step "Wiring keyboard layout refresh into lock Service.qml"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 85 Service.qml edit failed"; }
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
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. The edited files must still parse ---
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/lock/KeyboardLayoutModel.js" || die "KeyboardLayoutModel.js fails node --check after the patch"
else
  warn "node not found, skipping KeyboardLayoutModel.js syntax check"
fi
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/lock/LockView.qml" || warn "qmllint reported issues on patched LockView.qml (missing Quickshell imports also trip it; see output above)"
  qmllint "$FORK_OUT/shell/plugins/lock/Service.qml" || warn "qmllint reported issues on patched Service.qml (missing Quickshell imports also trip it; see output above)"
else
  warn "qmllint not found, skipping QML parse check"
fi

printf 'lock layout label patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 85: lock screen shows the active keyboard layout under the password field (PR #20347)"
