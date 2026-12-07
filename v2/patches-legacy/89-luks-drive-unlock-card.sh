#!/usr/bin/env bash
# Hexciri fork patch 89: ask for encrypted drive passwords in the shell's
# password card (upstream PR #20099, Devi 2026-11-28 re-triage).
# Upstream: https://github.com/omacom/omarchy/pull/20099
# Verified against the PR's actual .diff (2026-11-28) and the live fork
# files: pin tarball 94a8c3c + install.sh rename map (the fork's live
# PolkitAgent.qml / shell.json state; no earlier patch touches either
# file, only patch 56 mentions the drive flow in a comment).
#
# This is runtime unlock of encrypted REMOVABLE drives, NOT boot/root
# LUKS and NOT Plymouth: the shell's polkit card asks for the passphrase
# and unlocks the drive itself with udisksctl, so a wrong passphrase
# shakes the card and is asked again instead of failing out to udiskie.
#
# What the PR has, and what the fork takes:
#   1. bin/omarchy-drive-unlock (new upstream) -> SKIPPED: patch 56
#      already created bin/hexciri-drive-unlock from the NEWER merged
#      version (PR #20412), renamed hexciri-shell -q hexciri.polkit
#      unlockDrive. Nothing to add here; this patch is the shell side
#      that bin has been calling into since patch 56.
#   2. default/hypr/autostart.lua (udiskie --password-prompt) ->
#      SKIPPED: udiskie is gone in the fork. Patch 56 replaced the
#      autostart line with hexciri-drive-automount, which calls
#      hexciri-drive-unlock itself for locked LUKS partitions. There
#      is no --password-prompt line left to extend.
#   3. shell/plugins/polkit/PolkitAgent.qml -> PORTED below: the
#      drive queue (one card at a time), the unlockDrive ShellIpc
#      method, the drive card (beginDrive / driveChecked / the
#      submitResponse drive branch), the driveUnlock Process that
#      feeds the passphrase over stdin, and the nextDrive() wake-ups
#      on closeTimer / onIsActiveChanged. A polkit request arriving
#      while a drive is being asked for takes the card and the drive
#      waits first in line (beginFlow re-queue).
#   4. default/i18n/en/shell.json -> PORTED below: one key,
#      "polkit.unlockDrive": "Unlock %1". Other locales fall back to
#      English, exactly as upstream ships it (en only).
#
# Renames applied (rename map, verified against the live fork state):
#   omarchy.polkit -> hexciri.polkit (ShellIpc target; this is what
#     bin/hexciri-drive-unlock already calls since patch 56, so the
#     two sides finally meet), omarchy-drive-unlock ->
#     hexciri-drive-unlock (comments), "omarchy drive unlock failed"
#     -> "hexciri drive unlock failed" (console.warn). The
#     /org/hexciri/PolkitAgent path, hexciri-hw-laptop-closed and the
#     hexciri-polkit layer namespace are already renamed in the live
#     file and are NOT touched by this patch.
#
# Caveat (do not over-claim): patch 56's own header already warned
# that a locked LUKS partition fires hexciri-drive-unlock into a
# shell with no unlockDrive target. This patch closes exactly that
# gap. Devi has no LUKS, so this is untestable on his hardware; the
# live check is a locked USB stick on a machine with one (see the
# README section). The QML is not compiled in this VM (no qmllint
# here); the live shell reload is the compile check.
#
# Standalone: bash v2/patches/89-luks-drive-unlock-card.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A partially-patched tree dies rather than
#   skipping (one half present without the other means a broken
#   earlier run, never a clean state).
#
# Syntax check note: QML is not code bash can check; the patch
# validates the edited file by grep (every new symbol present
# exactly once, no leftover upstream names) and bash -n applies to
# this script itself.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "89-luks-drive-unlock-card.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "89-luks-drive-unlock-card.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. PolkitAgent.qml: drive queue + unlockDrive IPC + drive card ---
step "Adding encrypted-drive unlock card to shell/plugins/polkit/PolkitAgent.qml"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 89 PolkitAgent.qml edit failed"; }
import sys

root = sys.argv[1]
qml_path = root + "/shell/plugins/polkit/PolkitAgent.qml"

MARK_QML = "property string driveDevice"
MARK_JSON = '"polkit.unlockDrive"'


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _once(text, old, new, what, where):
    if text.count(old) != 1:
        _die('anchor for %s occurs %d times in %s, want exactly 1' % (what, text.count(old), where))
    return text.replace(old, new, 1)


try:
    with open(qml_path) as f:
        qml = f.read()
except FileNotFoundError:
    _die("%s not found in fork tree, cannot add the drive unlock card" % qml_path)

json_path = root + "/default/i18n/en/shell.json"
try:
    with open(json_path) as f:
        js = f.read()
except FileNotFoundError:
    _die("%s not found in fork tree, cannot add polkit.unlockDrive" % json_path)

qml_done = MARK_QML in qml
json_done = MARK_JSON in js
if qml_done and json_done:
    print("PolkitAgent.qml drive unlock card already present, skipping")
    print("shell.json polkit.unlockDrive already present, skipping")
elif qml_done or json_done:
    _die("partially patched tree: PolkitAgent.qml done=%s, shell.json done=%s; refusing to skip a half-applied patch 89" % (qml_done, json_done))
else:
    # E1. Drive state + one-card-at-a-time visibility.
    qml = _once(qml,
                '  property int shakeOffset: 0\n\n  readonly property bool dialogVisible: polkitAgent.isActive || closing\n',
                '  property int shakeOffset: 0\n\n'
                '  // The encrypted drive being asked for (hexciri-drive-unlock), not polkit:\n'
                '  // the card unlocks it with the password itself, so a wrong one is asked again.\n'
                '  property string driveDevice: ""\n'
                '  property string driveLabel: ""\n'
                '  // Drives waiting their turn, as { device, label }: one card at a time.\n'
                '  property var driveQueue: []\n\n'
                '  readonly property bool dialogVisible: polkitAgent.isActive || driveDevice !== "" || closing\n',
                "drive state properties", "PolkitAgent.qml")
    # E2. A drive's label stands alone: no polkit program is appended.
    qml = _once(qml,
                '  function authorizationLabel(message) {\n'
                '    if (currentLabel !== "") return currentLabel + " · " + PolkitModel.promptProgram(message)\n',
                '  function authorizationLabel(message) {\n'
                '    if (driveDevice !== "") return currentLabel\n'
                '    if (currentLabel !== "") return currentLabel + " · " + PolkitModel.promptProgram(message)\n',
                "authorizationLabel drive branch", "PolkitAgent.qml")
    # E3. The unlockDrive IPC method, next to expect(), on the
    # hexciri.polkit target bin/hexciri-drive-unlock already calls.
    qml = _once(qml,
                '  ShellIpc {\n'
                '    target: "hexciri.polkit"\n'
                '    function expect(program: string, label: string): string {\n'
                '      root.expected = { program: program, label: label, until: Date.now() + 60000 }\n'
                '      return "ok"\n'
                '    }\n'
                '  }\n',
                '  ShellIpc {\n'
                '    target: "hexciri.polkit"\n'
                '    function expect(program: string, label: string): string {\n'
                '      root.expected = { program: program, label: label, until: Date.now() + 60000 }\n'
                '      return "ok"\n'
                '    }\n'
                '    function unlockDrive(device: string, label: string): string {\n'
                '      root.queueDrive(device, label)\n'
                '      return "ok"\n'
                '    }\n'
                '  }\n',
                "ShellIpc unlockDrive", "PolkitAgent.qml")
    # E4. The drive queue: enqueue, take the next one, begin it, and
    # handle the unlock result (wrong passphrase shakes and re-asks).
    qml = _once(qml,
                '    if (responseRequired) submitted = false\n'
                '  }\n\n'
                '  function beginFlow() {\n',
                '    if (responseRequired) submitted = false\n'
                '  }\n\n'
                '  function queueDrive(device, label) {\n'
                '    if (device === driveDevice || driveQueue.some(function(d) { return d.device === device })) return\n'
                '    driveQueue = driveQueue.concat([{ device: device, label: label }])\n'
                '    nextDrive()\n'
                '  }\n\n'
                '  function nextDrive() {\n'
                '    if (driveDevice !== "" || polkitAgent.isActive || closing || driveQueue.length === 0) return\n'
                '    var next = driveQueue[0]\n'
                '    driveQueue = driveQueue.slice(1)\n'
                '    beginDrive(next.device, next.label)\n'
                '  }\n\n'
                '  function beginDrive(device, label) {\n'
                '    resetSnapshot()\n'
                '    driveDevice = device\n'
                '    driveLabel = label\n'
                '    currentLabel = I18n.t("polkit.unlockDrive").replace("%1", label)\n'
                '    responseRequired = true\n'
                '    Qt.callLater(refocus)\n'
                '  }\n\n'
                '  function driveChecked(device, exitCode, error) {\n'
                '    if (exitCode === 0) driveQueue = driveQueue.filter(function(d) { return d.device !== device })\n'
                '    // An answer for a drive no longer asked for (cancelled, or set aside for polkit).\n'
                '    if (device !== driveDevice) return\n'
                '    if (exitCode !== 0 && /Incorrect passphrase|No passphrase/.test(error)) {\n'
                '      triggerFailureFeedback()\n'
                '      return\n'
                '    }\n'
                '    if (exitCode !== 0) console.warn("hexciri drive unlock failed: " + error.trim())\n'
                '    driveDevice = ""\n'
                '    closing = true\n'
                '    closeTimer.restart()\n'
                '  }\n\n'
                '  function beginFlow() {\n',
                "drive queue functions", "PolkitAgent.qml")
    # E5. Polkit's own request takes the card; a drive being asked for
    # waits first in line.
    qml = _once(qml,
                '  function beginFlow() {\n'
                '    closeTimer.stop()\n',
                '  function beginFlow() {\n'
                '    // Polkit\'s own request takes the card; a drive being asked for waits first in line.\n'
                '    if (driveDevice !== "") {\n'
                '      driveQueue = [{ device: driveDevice, label: driveLabel }].concat(driveQueue)\n'
                '      driveDevice = ""\n'
                '    }\n'
                '    closeTimer.stop()\n',
                "beginFlow drive re-queue", "PolkitAgent.qml")
    # E6. Submit for a drive: udisksctl unlock over stdin, never argv.
    qml = _once(qml,
                '  function submitResponse() {\n'
                '    var flow = polkitAgent.flow\n',
                '  function submitResponse() {\n'
                '    if (driveDevice !== "") {\n'
                '      if (submitted) return\n'
                '      submitted = true\n'
                '      errorFlash = false\n'
                '      driveUnlock.secret = passwordInput.text\n'
                '      driveUnlock.device = driveDevice\n'
                '      driveUnlock.command = ["udisksctl", "unlock", "--no-user-interaction", "--block-device", driveDevice, "--key-file", "/dev/stdin"]\n'
                '      driveUnlock.stdinEnabled = true\n'
                '      driveUnlock.running = true\n'
                '      passwordInput.text = ""\n'
                '      keyCatcher.forceActiveFocus()\n'
                '      return\n'
                '    }\n'
                '    var flow = polkitAgent.flow\n',
                "submitResponse drive branch", "PolkitAgent.qml")
    # E7. Cancelling clears the drive being asked for.
    qml = _once(qml,
                '  function cancelRequest() {\n'
                '    var flow = polkitAgent.flow\n'
                '    passwordInput.text = ""\n',
                '  function cancelRequest() {\n'
                '    var flow = polkitAgent.flow\n'
                '    driveDevice = ""\n'
                '    passwordInput.text = ""\n',
                "cancelRequest drive clear", "PolkitAgent.qml")
    # E8. When the card closes, take the next queued drive.
    qml = _once(qml,
                '    onTriggered: {\n'
                '      closing = false\n'
                '      resetSnapshot()\n'
                '    }\n'
                '  }\n\n'
                '  Timer {\n'
                '    id: errorTimer\n',
                '    onTriggered: {\n'
                '      closing = false\n'
                '      resetSnapshot()\n'
                '      root.nextDrive()\n'
                '    }\n'
                '  }\n\n'
                '  Timer {\n'
                '    id: errorTimer\n',
                "closeTimer nextDrive", "PolkitAgent.qml")
    # E9. The unlock process: password over stdin, closing stdin ends it.
    qml = _once(qml,
                '    onExited: root.laptopClosed = String(laptopClosedOut.text || "").trim() === "closed"\n'
                '  }\n\n'
                '  PolkitAgent {\n',
                '    onExited: root.laptopClosed = String(laptopClosedOut.text || "").trim() === "closed"\n'
                '  }\n\n'
                '  // The password goes over stdin, never argv, and closing stdin ends it.\n'
                '  Process {\n'
                '    id: driveUnlock\n'
                '    property string secret: ""\n'
                '    property string device: ""\n'
                '    stderr: StdioCollector { id: driveUnlockError; waitForEnd: true }\n'
                '    onStarted: {\n'
                '      write(secret)\n'
                '      secret = ""\n'
                '      stdinEnabled = false\n'
                '    }\n'
                '    onExited: function(exitCode) { root.driveChecked(device, exitCode, String(driveUnlockError.text || "")) }\n'
                '  }\n\n'
                '  PolkitAgent {\n',
                "driveUnlock Process", "PolkitAgent.qml")
    # E10. When polkit goes quiet, take the next queued drive.
    qml = _once(qml,
                '    onIsActiveChanged: {\n'
                '      if (isActive) root.syncFromFlow()\n'
                '      else if (!root.closing) root.resetSnapshot()\n'
                '    }\n',
                '    onIsActiveChanged: {\n'
                '      if (isActive) root.syncFromFlow()\n'
                '      else if (!root.closing) {\n'
                '        root.resetSnapshot()\n'
                '        root.nextDrive()\n'
                '      }\n'
                '    }\n',
                "onIsActiveChanged nextDrive", "PolkitAgent.qml")

    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited PolkitAgent.qml on disk.
    for needle, want in (('property string driveDevice: ""', 1), ('property string driveLabel: ""', 1),
                   ('property var driveQueue: []', 1), ('function unlockDrive(device: string, label: string)', 1),
                   ('function queueDrive(device, label)', 1), ('function nextDrive()', 1),
                   ('function beginDrive(device, label)', 1), ('function driveChecked(device, exitCode, error)', 1),
                   ('    id: driveUnlock\n', 1), ('root.nextDrive()', 2), ('I18n.t("polkit.unlockDrive")', 1),
                   ('["udisksctl", "unlock", "--no-user-interaction", "--block-device", driveDevice, "--key-file", "/dev/stdin"]', 1)):
        if qml.count(needle) != want:
            _die('patched PolkitAgent.qml has %r %d times, want exactly %d' % (needle, qml.count(needle), want))
    if 'omarchy.polkit' in qml or 'omarchy-drive-unlock' in qml or 'omarchy drive unlock' in qml:
        _die('patched PolkitAgent.qml still carries an upstream omarchy name')
    with open(qml_path, "w") as f:
        f.write(qml)
    print("patched: shell/plugins/polkit/PolkitAgent.qml drive unlock card added")

    # E11. The i18n key the card reads (en only, as upstream ships it).
    js = _once(js,
               '  "polkit.enterPassword": "Enter password",\n',
               '  "polkit.enterPassword": "Enter password",\n'
               '  "polkit.unlockDrive": "Unlock %1",\n',
               "polkit.unlockDrive key", "shell.json")
    if js.count('"polkit.unlockDrive"') != 1:
        _die('patched shell.json has "polkit.unlockDrive" %d times, want exactly 1' % js.count('"polkit.unlockDrive"'))
    with open(json_path, "w") as f:
        f.write(js)
    print("patched: default/i18n/en/shell.json polkit.unlockDrive added")

# --- final on-disk validation: both edits present exactly once ---
with open(qml_path) as f:
    qml = f.read()
with open(json_path) as f:
    js = f.read()
if qml.count("property string driveDevice") != 1 or qml.count("function unlockDrive(device: string, label: string)") != 1:
    print("ERROR: PolkitAgent.qml drive unlock card missing on disk after edit", file=sys.stderr)
    sys.exit(1)
if js.count('"polkit.unlockDrive"') != 1:
    print("ERROR: shell.json polkit.unlockDrive missing on disk after edit", file=sys.stderr)
    sys.exit(1)
print("PolkitAgent.qml + shell.json edits verified on disk")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'luks drive unlock card patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 89: encrypted-drive unlock card added to the shell polkit agent (PR #20099; hexciri-drive-unlock finally has its shell side)"
