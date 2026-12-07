#!/usr/bin/env bash
# Hexciri fork patch 97: fingerprint setup panel (PR #20337, merged
# 10870ca48, "Add a full-screen fingerprint setup panel"), PANEL SLICE.
# Patch 40 already took the PAM slice (hexciri-apply-fingerprint-pam +
# setup refactor); this patch lands the rest: the panel plugin
# (Panel.qml, EnrollView.qml, Enrollment.qml, EnrollmentModel.js,
# manifest.json), the enroll event backend
# (bin/hexciri-setup-security-fingerprint-enroll), the setup script's
# panel-summon preamble, the menu entry (now calls the setup directly,
# the panel does the summoning), the fingerprint.* i18n keys, and the
# shell/plugins README catalog row + section.
#
# What it does on the machine: Setup > Security > Fingerprint (or the
# first-run invitation, which already calls the setup with no terminal)
# summons the full-screen panel instead of opening a terminal. The
# panel runs the enroll helper through pkexec, which installs the
# packages, enrolls one finger, asks for a verifying touch, then sets
# up PAM for sudo, polkit and the lock screen. A failure the status
# line cannot explain closes the panel and opens the run's log
# (~/.local/state/hexciri/fingerprint.log) in a floating terminal;
# a reader its platform keeps off hands over to
# hexciri-setup-security-fingerprint --terminal. --terminal, or a
# session with no shell to summon from (SSH, a console), runs the
# terminal flow in place, exactly as before. Demo modes need no reader
# or root: hexciri-shell shell summon hexciri.fingerprint
# '{"demo": true}' / '{"demo": "fail"}'.
#
# Fork adaptations (rename map already ran; this patch writes the
# post-rename text directly):
# - hexciri.fingerprint plugin id (rename map: omarchy. -> hexciri.),
#   hexciri-shell / hexciri-launch-* / hexciri-setup-* command names,
#   HEXCIRI_PATH, ~/.local/state/hexciri, /usr/share/hexciri/bin.
# - The enroll helper runs as root through pkexec with a PATH of
#   system directories upstream (/usr/bin bins). Hexciri bins live in
#   /usr/share/hexciri/bin, never /usr/bin, so the helper's PATH
#   prepends /usr/share/hexciri/bin: without it the bare
#   hexciri-hw-fingerprint / hexciri-pkg-missing /
#   hexciri-apply-fingerprint-pam / hexciri-apply-lock calls inside
#   enroll() all fail with "command not found" under pkexec.
# - libfprint-git -> libfprint (installer's rename rule; the
#   Framework 13 Goodix reader is driven by stock libfprint).
# - Panel log terminal: --app-id=org.hexciri.terminal,
#   --title=Hexciri (rename map: omarchy. -> hexciri., Omarchy ->
#   Hexciri). Layer-shell namespace hexciri-fingerprint.
# - The setup script's --terminal arg already exists (patch 40), so
#   no args-line change here; only the summon preamble is added.
#
# Skipped from the PR, deliberately:
# - install/user/first-run/setup-fingerprint.hook (the fork has no
#   install/user/first-run/ provisioning tree; patch 40's note stands).
# - docs/file-layout.md, manual/37-hardware-authentication.md (docs/
#   and manual/ are not in FORK_OUT; the panel is covered by the
#   plugins README section below instead).
# - test/ changes (test/ is not in FORK_OUT; no existing patch touches
#   tests). EnrollmentModel.js is node-checked by this patch instead
#   (same assertions as upstream's fingerprint-panel-test.sh, run
#   inline below).
# - No etc/ files are staged, so patch 79's placement step needs no
#   extension (it enumerates etc/ files explicitly; this patch adds
#   none). Panel/bin/default files land via the normal placement copy
#   (shell/default/bin -> /usr/share/hexciri).
#
# Standalone: bash v2/patches/97-fingerprint-panel.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Syntax check note: the two edited bins are bash -n checked; the new
# enroll bin likewise. EnrollmentModel.js is node --check'd plus the
# upstream panel-model assertions. The QML is balance-checked only
# (no qmllint in the build VM); the live PC check is opening the panel
# in demo mode after hexciri update.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "97-fingerprint-panel.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "97-fingerprint-panel.sh: $1" >&2; exit 1; }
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
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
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
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}

# --- 1. Enroll event backend + panel plugin, omarchy PR #20337 ---
step "Fingerprint panel: enroll backend + panel plugin"
install_new_file "bin/hexciri-setup-security-fingerprint-enroll" 755 <<'HEXCIRI_EOF_BIN_HEXCIRI_SETUP_SECURITY_FINGERPRINT_ENROLL'
#!/bin/bash

# omarchy:summary=Enroll one finger and set up fingerprint authentication, reporting progress as events
# omarchy:args=status | enroll <finger> | demo <finger> | demo-fail <finger>
# omarchy:hidden=true

# What the fingerprint panel runs. It prints one event per line for the panel
# to draw, and never asks anything on a terminal.
#
#   status             As the user: the reader and the enrolled fingers.
#   enroll <finger>    As root, through pkexec: everything
#                      hexciri-setup-security-fingerprint --terminal does, for
#                      one finger: packages, enrollment, a verifying touch, then
#                      PAM for sudo, polkit and the lock screen.
#   demo <finger>      As the user: the same events on a timer, touching
#                      nothing, to look at the panel.
#   demo-fail <finger> The same, failing at the package install.
#
# Events: step <name>, scan <type>, stages <n>, stage <n>, retry <reason>,
# enrolled, matched, done, fail <code>, and for status: finger <name>, ready.
#
# A line on stdin (or its end) cancels: once pkexec has made this root, the
# shell that started it can no longer signal it.

set -uo pipefail

fingers=(left-thumb left-index-finger left-middle-finger left-ring-finger left-little-finger
  right-thumb right-index-finger right-middle-finger right-ring-finger right-little-finger)

# Steps are also noted on stderr, which the panel keeps as the log it opens
# when a failure takes more than a line to explain.
emit() {
  printf '%s\n' "$*"
  [[ $1 == "step "* ]] && echo "== ${1#step } ==" >&2
  return 0
}

fail() {
  echo "Fingerprint setup stopped: $1" >&2
  emit "fail $1"
  exit 1
}

valid_finger() {
  local candidate
  for candidate in "${fingers[@]}"; do
    [[ $candidate == "$1" ]] && return 0
  done
  return 1
}

default_device() {
  local device
  device=$(busctl --system call net.reactivated.Fprint /net/reactivated/Fprint/Manager \
    net.reactivated.Fprint.Manager GetDefaultDevice 2>/dev/null) || return 0
  device=${device#o \"}
  echo "${device%\"}"
}

device_property() {
  [[ -n $1 ]] || return 0
  busctl --system get-property net.reactivated.Fprint "$1" net.reactivated.Fprint.Device "$2" 2>/dev/null
}

device_string() {
  device_property "$1" "$2" | sed -n 's/^s "\(.*\)"$/\1/p'
}

# Stop on a line from the panel, or when the panel goes away. The reader's own
# commands are ended at once; anything else (a package install, the PAM edits)
# finishes its step first, and the TERM trap ends the run after it.
watch_cancel() {
  read -r _
  kill -TERM $$ 2>/dev/null
  pkill -TERM -P $$ -x 'fprintd-enroll|fprintd-verify|sleep' 2>/dev/null
}

retry_reason() {
  case $1 in
    *-swipe-too-short) echo short ;;
    *-finger-not-centered) echo center ;;
    *-remove-and-retry) echo lift ;;
    *-too-fast) echo fast ;;
    *) echo again ;;
  esac
}

# fprintd-enroll's results as events. With a duplicate check the first stage is
# fprintd looking for the finger among those enrolled, not a step of this one.
enroll_events() {
  local duplicate_check=$1 line stages=0
  while IFS= read -r line; do
    [[ $line == "Enroll result: "* ]] || continue
    case ${line#Enroll result: } in
      enroll-stage-passed) (( ++stages > duplicate_check )) && emit "stage $(( stages - duplicate_check ))" ;;
      enroll-completed) emit "enrolled" ;;
      enroll-duplicate) emit "fail duplicate" ;;
      enroll-data-full) emit "fail full" ;;
      enroll-disconnected) emit "fail disconnected" ;;
      enroll-failed | enroll-unknown-error) ;;
      *) emit "retry $(retry_reason "${line#Enroll result: }")" ;;
    esac
  done
}

# fprintd-verify marks each result " (done)" or " (not done)"; one that isn't
# done is a retry, whatever its name. The final result is the caller's to read.
verify_events() {
  local line
  while IFS= read -r line; do
    [[ $line == "Verify result: "* ]] || continue
    line=${line#Verify result: }
    if [[ $line == *" (not done)" ]]; then
      emit "retry $(retry_reason "${line% (*}")"
    fi
  done
}

# Ends whatever a run left behind, however it ended.
cleanup() {
  [[ -z $watcher ]] || kill "$watcher" 2>/dev/null
  stop_stages_watcher
  [[ -z $tool_output ]] || rm -f "$tool_output"
}

stop_stages_watcher() {
  [[ -n $stages_watcher ]] || return 0
  pkill -P "$stages_watcher" 2>/dev/null
  kill "$stages_watcher" 2>/dev/null
  stages_watcher=""
}

status() {
  local device
  device=$(default_device)
  emit "scan $(device_string "$device" scan-type)"
  # fprintd isn't installed before the first setup. Where it is, a list that
  # fails (the daemon still starting) is not an empty one: ask again before
  # letting the panel pick a finger the reader may already hold.
  local listed attempt
  if hexciri-cmd-present fprintd-list; then
    for attempt in 1 2 3; do
      if listed=$(fprintd-list "$(id -un)" 2>/dev/null); then
        sed -n 's/^ - #[0-9]*: \([a-z-]*\)$/finger \1/p' <<<"$listed"
        break
      fi
      sleep 0.5
    done
  fi
  emit "ready"
}

demo-fail() {
  emit "step packages"; sleep 1.2
  echo "error: failed to synchronize all databases (unable to lock database)" >&2
  echo "error: this is the demo's stand-in for a package install that failed" >&2
  fail packages
}

demo() {
  local stage
  emit "step packages"; sleep 0.9
  emit "step sensor"; sleep 0.7
  emit "scan press"
  emit "step enroll"
  emit "stages 12"
  for stage in {1..11}; do
    sleep 0.55
    if (( stage == 5 )); then
      emit "retry center"
      sleep 1.4
    fi
    emit "stage $stage"
  done
  sleep 0.55
  emit "enrolled"
  emit "step verify"; sleep 1.6
  emit "matched"
  emit "step secure"; sleep 1.2
  emit "done"
}

enroll() {
  local finger=$1 user device hook
  local packages=(libfprint fprintd usbutils) libfprint_owner duplicate_check=0 attempt status

  (( EUID == 0 )) || fail not-root
  # pkexec clears the environment, HEXCIRI_PATH with it, and root runs only
  # the packaged Hexciri: its commands on a PATH of system directories
  # plus /usr/share/hexciri/bin (Hexciri bins live there, never /usr/bin),
  # and the files hexciri-apply-lock installs from the packaged tree.
  export PATH=/usr/share/hexciri/bin:/usr/local/sbin:/usr/local/bin:/usr/bin:/usr/sbin:/bin:/sbin
  export HEXCIRI_PATH=/usr/share/hexciri
  cd /
  [[ ${PKEXEC_UID:-} =~ ^[0-9]+$ ]] || fail not-root
  user=$(id -nu "$PKEXEC_UID") || fail not-root

  emit "step packages"
  # Only events go to stdout: anything a command prints there would be read as one.
  hexciri-hw-fingerprint >&2 || fail no-reader
  # libfprint-git conflicts with stock libfprint, which --ask 4 replaces in one
  # transaction. A reader on a vendor's TOD fork keeps that fork instead.
  libfprint_owner=$(pacman -Qqo /usr/lib/libfprint-2.so.2 2>/dev/null || true)
  if [[ -n $libfprint_owner && $libfprint_owner != "libfprint" && $libfprint_owner != "libfprint-git" ]]; then
    packages=(fprintd usbutils)
  fi
  if hexciri-pkg-missing "${packages[@]}" >&2; then
    pacman -S --needed --noconfirm --ask 4 -- "${packages[@]}" </dev/null >&2 || fail packages
  fi

  emit "step sensor"
  # A just-installed fprintd starts on the first call and can take a moment.
  for attempt in {1..10}; do
    device=$(default_device)
    [[ -n $device ]] && break
    sleep 0.5
  done
  if [[ -z $device ]]; then
    # A reader its platform keeps off until the owner agrees (Touch ID) is
    # turned on by the terminal setup, which explains and asks first; the
    # panel hands over to it.
    hook=$(hexciri-lifecycle-dispatch --resolve enable-fingerprint 2>/dev/null || true)
    [[ -n $hook ]] && fail platform
    fail no-reader
  fi
  emit "scan $(device_string "$device" scan-type)"
  # Touch ID runs a duplicate check that needs no touch, as an extra first stage.
  if [[ $(device_string "$device" name) == "Apple secure enclave fingerprint sensor" ]]; then
    duplicate_check=1
  fi

  emit "step enroll"
  # The stage count is only known while a device is claimed, so ask alongside.
  (
    for attempt in {1..80}; do
      stages=$(device_property "$device" num-enroll-stages | sed -n 's/^i \([0-9]*\)$/\1/p')
      if (( ${stages:-0} > duplicate_check )); then
        emit "stages $(( stages - duplicate_check ))"
        break
      fi
      sleep 0.25
    done
  ) </dev/null &
  stages_watcher=$!
  # The authorization that made this root may itself have been a fingerprint
  # touch, and pam_fprintd can still hold the reader for a moment after it. A
  # claim refused for that is tried again, not reported as a failed scan.
  tool_output=$(mktemp)
  for attempt in {1..15}; do
    fprintd-enroll -f "$finger" "$user" </dev/null 2>&1 | tee "$tool_output" | enroll_events "$duplicate_check"
    status=${PIPESTATUS[0]}
    grep -v '^Enroll result: ' "$tool_output" >&2
    if (( status == 0 )) || ! grep -qi 'already claimed' "$tool_output"; then
      break
    fi
    sleep 1
  done
  stop_stages_watcher
  (( status == 0 )) || fail enroll

  # Only a touch that didn't match is worth another try; a reader that went
  # away, or any other error, ends it there.
  emit "step verify"
  for attempt in 1 2 3; do
    fprintd-verify -f "$finger" "$user" </dev/null 2>&1 | tee "$tool_output" | verify_events
    status=${PIPESTATUS[0]}
    grep -v '^Verify result: ' "$tool_output" >&2
    if (( status == 0 )); then
      emit "matched"
      break
    fi
    grep -q '^Verify result: verify-disconnected' "$tool_output" && fail disconnected
    grep -q '^Verify result: verify-no-match' "$tool_output" || fail verify
    (( attempt < 3 )) || fail no-match
    emit "retry nomatch"
  done

  # PAM comes last, once a print is enrolled and verified, so a reader libfprint
  # can't drive never leaves the stacks pointing at pam_fprintd.
  emit "step secure"
  hexciri-apply-fingerprint-pam >&2 </dev/null || fail secure
  hexciri-apply-lock >&2 </dev/null || fail secure
  [[ -f /etc/pam.d/hexciri-lock-fingerprint ]] || fail secure
  emit "done"
}

mode=${1:-}
finger=${2:-}

if [[ $mode == "status" ]]; then
  status
  exit 0
fi

if [[ $mode != "enroll" && $mode != "demo" && $mode != "demo-fail" ]] || ! valid_finger "$finger"; then
  echo "Usage: hexciri-setup-security-fingerprint-enroll status | enroll <finger> | demo <finger> | demo-fail <finger>" >&2
  exit 2
fi

watcher="" stages_watcher="" tool_output=""
trap 'exit 130' TERM
trap cleanup EXIT
watch_cancel <&0 &
watcher=$!

"$mode" "$finger"
HEXCIRI_EOF_BIN_HEXCIRI_SETUP_SECURITY_FINGERPRINT_ENROLL

install_new_file "shell/plugins/panels/fingerprint/Panel.qml" 644 <<'HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_PANEL_QML'
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Full-screen fingerprint setup: a big fingerprint on a darkened scrim with one
// status line. Summoning it registers the next free finger, running the whole
// setup in the background (packages, enrollment, a verifying touch, PAM for
// sudo, polkit and the lock screen) after one authorization prompt, which is
// asked before the panel shows so the two never share the screen. Once a
// finger is registered it signs off and closes by itself; dismissing it
// earlier stops a run in flight. hexciri-setup-security-fingerprint summons it.
//
// A failure the status line can't explain closes the panel and opens what the
// commands said in a floating terminal.
//
// For looking at it without touching root or the reader:
//   hexciri-shell shell summon hexciri.fingerprint '{"demo": true}'
//   hexciri-shell shell summon hexciri.fingerprint '{"demo": "fail"}'
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  // Fades the whole panel out after the sign-off.
  property real veil: 1

  NumberAnimation {
    id: fadeOut
    target: root
    property: "veil"
    to: 0
    duration: Style.duration(240)
    easing.type: Easing.OutCubic
    onFinished: root.dismiss()
  }

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") || {} } catch (e) {}
    enrollment.demo = payload.demo === true || payload.demo === "fail"
    enrollment.demoFails = payload.demo === "fail"
    enrollment.cancel()
    fadeOut.stop()
    root.veil = 1
    root.opened = true
    enrollment.begin()
  }

  function close() {
    root.opened = false
    enrollment.cancel()
    fadeOut.stop()
    view.settle()
  }

  function dismiss() {
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "hexciri.fingerprint")
    else close()
  }

  Enrollment {
    id: enrollment
    reason: Commons.I18n.t("fingerprint.authorize")
    // A dismissed authorization prompt ends it there: nothing was shown yet.
    onDismissedChanged: if (dismissed && root.opened) Qt.callLater(root.dismiss)
    onFailureKindChanged: {
      if (!root.opened || failureKind === "" || failureKind === "line") return
      if (failureKind === "terminal") {
        // A reader its platform keeps off: the terminal setup explains what
        // turning it on means, asks, and carries on from there.
        Quickshell.execDetached(["hexciri-launch-floating-terminal-with-presentation",
          "hexciri-setup-security-fingerprint --terminal"])
      } else {
        // What the commands said, at the end, where the error is.
        Quickshell.execDetached(["setsid", "uwsm-app", "--", "xdg-terminal-exec", "--app-id=org.hexciri.terminal",
          "--title=Hexciri", "-e", "less", "+G", logPath])
      }
      // Dismissing resets the failure this handler is answering, so let the
      // change settle first.
      Qt.callLater(root.dismiss)
    }
  }

  PanelWindow {
    id: window
    // Right-to-left languages read this window mirrored.
    Binding { target: window.contentItem; property: "LayoutMirroring.enabled"; value: Commons.I18n.rightToLeft }
    Binding { target: window.contentItem; property: "LayoutMirroring.childrenInherit"; value: true }

    // The authorization prompt comes first, on its own: the panel only maps
    // once the helper is running, or there is something else to say.
    visible: root.opened && enrollment.phase !== "idle" && enrollment.phase !== "auth"
    // Mapped hidden, so take the focus and open the transmission once the
    // surface is actually on screen.
    onVisibleChanged: {
      if (visible) Qt.callLater(function() {
        if (root.opened && window.visible) view.transmit()
      })
    }
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "hexciri-fingerprint"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.82)
      opacity: root.veil

      // A stray click must not throw away a scan in flight.
      MouseArea {
        anchors.fill: parent
        onClicked: if (!enrollment.busy) root.dismiss()
      }
    }

    EnrollView {
      id: view
      anchors.fill: parent
      ctl: enrollment
      onCloseRequested: root.dismiss()
      onSignedOff: if (root.opened) fadeOut.restart()
      opacity: root.veil
    }
  }
}
HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_PANEL_QML

install_new_file "shell/plugins/panels/fingerprint/EnrollView.qml" 644 <<'HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_ENROLLVIEW_QML'
import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons

// A big fingerprint on a dark scrim with one status line under it. It arrives
// as a scratchy transmission, then lights up along its ridges from the core
// outward, a little further for every touch the reader accepts.
Item {
  id: view

  required property var ctl

  signal closeRequested()

  // The scrim is near-black whatever the theme, so this palette is fixed.
  readonly property color onScrimDim: Qt.rgba(1, 1, 1, 0.6)
  readonly property color onScrimUrgent: "#ff6b6b"
  readonly property color tone: ctl.phase === "failed" ? onScrimUrgent : Commons.Color.accent

  readonly property string retryText: {
    switch (ctl.hint) {
    case "short": return Commons.I18n.t("fingerprint.retryShort")
    case "center": return Commons.I18n.t("fingerprint.retryCenter")
    case "lift": return Commons.I18n.t("fingerprint.retryLift")
    case "fast": return Commons.I18n.t("fingerprint.retryFast")
    case "nomatch": return Commons.I18n.t("fingerprint.retryNoMatch")
    case "again": return Commons.I18n.t("fingerprint.retryAgain")
    }
    return ""
  }

  readonly property string failureText: {
    switch (ctl.failure) {
    case "no-reader": return Commons.I18n.t("fingerprint.failNoReader")
    case "duplicate": return Commons.I18n.t("fingerprint.failDuplicate")
    case "full": return Commons.I18n.t("fingerprint.failFull")
    case "disconnected": return Commons.I18n.t("fingerprint.failDisconnected")
    case "enroll": return Commons.I18n.t("fingerprint.failEnroll")
    case "no-match": return Commons.I18n.t("fingerprint.failNoMatch")
    case "denied": return Commons.I18n.t("fingerprint.failDenied")
    }
    return Commons.I18n.t("fingerprint.failStopped")
  }

  readonly property string statusText: {
    var swipe = ctl.scanType === "swipe"
    switch (ctl.phase) {
    case "full": return Commons.I18n.t("fingerprint.allEnrolled")
    case "setup": return Commons.I18n.t("fingerprint.preparing")
    case "enroll":
      if (retryText !== "") return retryText
      if (swipe) return ctl.stage === 0 ? Commons.I18n.t("fingerprint.swipe") : Commons.I18n.t("fingerprint.swipeAgain")
      return ctl.stage === 0 ? Commons.I18n.t("fingerprint.touch") : Commons.I18n.t("fingerprint.touchAgain")
    case "verify":
      if (retryText !== "") return retryText
      return swipe ? Commons.I18n.t("fingerprint.verifySwipe") : Commons.I18n.t("fingerprint.verifyTouch")
    case "secure": return Commons.I18n.t("fingerprint.secure")
    case "done": return Commons.I18n.t("fingerprint.done")
    case "failed": return failureText
    }
    return ""
  }

  // The scratchy transmission: noise is 1 at its worst and 0 when the picture
  // holds, redrawn on every frame of the timer. The panel opens on it settling,
  // and signs off on it breaking up again once a finger is registered. Both
  // are skipped with animations off.
  property real noise: 0
  property int frame: 0
  property bool signingOff: false

  signal signedOff()

  function transmit() {
    forceActiveFocus()
    settle()
    if (Style.duration(1) > 0) noise = 1
  }

  function settle() {
    farewell.stop()
    signingOff = false
    noise = 0
  }

  Timer {
    interval: 45
    repeat: true
    running: view.noise > 0 || view.signingOff
    onTriggered: {
      view.frame++
      if (view.signingOff) {
        view.noise = Math.min(1, view.noise + 0.06)
        if (view.noise === 1) {
          view.signingOff = false
          view.signedOff()
        }
      } else {
        view.noise = Math.max(0, view.noise - 0.045)
      }
    }
  }

  // Leaves the result up long enough to read before signing off.
  Timer {
    id: farewell
    interval: 1400
    onTriggered: {
      if (Style.duration(1) <= 0) view.signedOff()
      else view.signingOff = true
    }
  }

  Connections {
    target: view.ctl
    function onPhaseChanged() {
      if (view.ctl.phase === "done") farewell.restart()
      else farewell.stop()
    }
  }

  focus: true
  Keys.onEscapePressed: view.closeRequested()
  // Enter tries again after a failure. A finished run signs off by itself.
  Keys.onReturnPressed: if (view.ctl.phase === "failed") view.ctl.begin()
  Keys.onEnterPressed: if (view.ctl.phase === "failed") view.ctl.begin()

  Column {
    anchors.centerIn: parent
    spacing: Style.space(28)

    Item {
      id: stage

      readonly property int bandCount: 14

      anchors.horizontalCenter: parent.horizontalCenter
      width: Style.space(264)
      height: width

    Item {
      id: whorl

      // The print as five ridges on a 24-unit grid, core first, each one the
      // centre line of a ridge of the Material Design fingerprint icon (Apache
      // 2.0), drawn one unit wide, with its length in those units.
      readonly property var ridges: [
        { length: 8.82, path: "M11.94 14.66C11.94 16.25 12.75 17.7 14.1 18.63C14.9 19.17 15.85 19.44 16.92 19.44C17.2 19.44 17.6 19.4 18.05 19.33" },
        { length: 23.25, path: "M9.75 21.29C8.9 20.4 8.45 19.9 7.83 18.8C7.2 17.65 6.84 16.2 6.84 14.66C6.84 11.96 9.15 9.77 12 9.77C14.85 9.77 17.16 11.96 17.16 14.66" },
        { length: 52.72, path: "M14.91 21.5C13.4 21.08 12.4 20.5 11.4 19.5C10.1 18.2 9.39 16.5 9.39 14.66C9.39 13.3 10.55 12.22 11.97 12.22C13.39 12.22 14.55 13.3 14.55 14.66C14.55 16 15.7 17.1 17.13 17.1C18.56 17.1 19.71 16 19.71 14.66C19.71 10.6 16.25 7.33 12 7.33C8.95 7.33 6.2 9.03 4.94 11.65C4.5 12.55 4.3 13.55 4.3 14.66C4.3 15.5 4.4 16.8 5 18.4" },
        { length: 19.81, path: "M3.5 9.22C4.45 7.9 5.65 6.85 7.07 6.1C10.1 4.55 14 4.55 17 6.1C18.4 6.85 19.6 7.9 20.5 9.22" },
        { length: 12.11, path: "M6.2 3.97C7.9 3 9.9 2.5 12.01 2.5C14.1 2.5 15.9 2.95 17.81 3.97" }
      ]
      readonly property real ridgeTotal: {
        var total = 0
        for (var i = 0; i < ridges.length; i++) total += ridges[i].length
        return total
      }
      // How much of the print is lit, 0 to 1, drawn along the ridges from the
      // core outward. Every accepted touch lights the same length of ridge,
      // however many touches this reader asks for.
      property real filled: view.ctl.phase === "failed" ? 1 : view.ctl.progress

      Behavior on filled {
        NumberAnimation { duration: Style.duration(280); easing.type: Easing.OutCubic }
      }

      anchors.fill: parent

      Repeater {
        model: whorl.ridges

        Shape {
          id: ridge
          required property var modelData
          required property int index
          // The length of ridge before this one, and how much of this one is lit.
          readonly property real before: {
            var sum = 0
            for (var i = 0; i < index; i++) sum += whorl.ridges[i].length
            return sum
          }
          readonly property real lit: Math.max(0, Math.min(modelData.length, whorl.filled * whorl.ridgeTotal - before))

          // Drawn on the 24-unit grid and scaled up, stroke and all.
          width: 24
          height: 24
          transform: Scale { xScale: whorl.width / 24; yScale: whorl.height / 24 }
          preferredRendererType: Shape.CurveRenderer

          ShapePath {
            strokeWidth: 1
            strokeColor: Qt.rgba(1, 1, 1, 0.3)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: ridge.modelData.path }
          }
          // The lit length, as the first dash of a pattern whose gap outruns
          // the ridge. Dashes are measured in stroke widths, here one unit.
          ShapePath {
            strokeWidth: 1
            strokeColor: ridge.lit > 0.01 ? view.tone : "transparent"
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            strokeStyle: ShapePath.DashLine
            dashPattern: [Math.max(0.01, ridge.lit), 1000]
            PathSvg { path: ridge.modelData.path }
          }
        }
      }
    }

      // The transmission: while it settles, the print is shown as bands torn
      // sideways, dropping out and coming back, under a scatter of scratches.
      Repeater {
        model: view.noise > 0 ? stage.bandCount : 0

        ShaderEffectSource {
          required property int index
          readonly property real band: stage.height / stage.bandCount

          sourceItem: whorl
          hideSource: true
          sourceRect: Qt.rect(0, index * band, stage.width, band)
          y: index * band
          width: stage.width
          height: band
          x: { view.frame; return (Math.random() - 0.5) * (Math.random() < 0.35 ? 2.4 : 0.5) * Style.space(70) * view.noise }
          opacity: { view.frame; return Math.random() < view.noise * 0.5 ? 0.15 : 1 }
        }
      }

      Repeater {
        model: view.noise > 0 ? 18 : 0

        Rectangle {
          x: { view.frame; return -Style.space(120) + Math.random() * (stage.width + Style.space(160)) }
          y: { view.frame; return Math.random() * stage.height }
          width: { view.frame; return Style.space(6) + Math.random() * Style.space(90) }
          height: Math.max(1, Style.space(1))
          color: "white"
          opacity: { view.frame; return Math.random() * 0.5 * view.noise }
        }
      }
    }

    Text {
      textFormat: Text.PlainText
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(view.width - Style.space(48), Style.space(520))
      // Hold the line's height while it is empty, so the print never shifts.
      text: view.statusText !== "" ? view.statusText : " "
      opacity: { view.frame; return view.noise > 0 && Math.random() < 0.5 ? 0.3 : 1 }
      color: view.ctl.phase === "failed" ? view.onScrimUrgent : view.onScrimDim
      font.family: Style.font.family
      font.pixelSize: Style.font.heading
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
    }
  }
}
HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_ENROLLVIEW_QML

install_new_file "shell/plugins/panels/fingerprint/Enrollment.qml" 644 <<'HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_ENROLLMENT_QML'
import QtQuick
import Quickshell
import Quickshell.Io
import "EnrollmentModel.js" as Model

// The state of one fingerprint registration, driven by
// hexciri-setup-security-fingerprint-enroll. The view only reads this: which
// step, how many touches are in, and how it ended. Everything privileged
// happens in the one pkexec'd run of that helper.
Item {
  id: root
  visible: false

  // Drives the same events from a timer, touching neither root nor the reader.
  property bool demo: false
  // With demo: fail at the package install, to look at how a failure opens.
  property bool demoFails: false

  // Why the authorization prompt is asking, shown on it in place of the bare
  // command line.
  property string reason: ""

  readonly property string helper: "hexciri-setup-security-fingerprint-enroll"
  // Everything the last run's commands said, for a failure that takes more
  // than a line to explain.
  readonly property string logPath: Quickshell.env("HOME") + "/.local/state/hexciri/fingerprint.log"

  // What the reader has, read each time a registration begins.
  property string scanType: ""
  property var enrolled: []
  property var pendingEnrolled: []
  readonly property bool allEnrolled: enrolled.length >= Model.FINGERS.length

  // idle | auth | setup | enroll | verify | secure | done | failed | full
  // (full: the reader already holds all ten fingers)
  property string phase: "idle"
  property string finger: ""
  property int stage: 0
  property int stages: 0
  property string hint: ""
  property string failure: ""
  // Set when the authorization prompt was dismissed, until the next run.
  property bool dismissed: false
  property bool cancelling: false
  property bool pendingStart: false
  // A registration asked for while the last run's helper was still stopping.
  property bool pendingBegin: false

  readonly property bool busy: ["auth", "setup", "enroll", "verify", "secure"].indexOf(phase) !== -1
  readonly property real progress: Model.progress(phase, stage, stages)
  // "line", "terminal" or "log" once a run has failed: see the model.
  readonly property string failureKind: phase === "failed" ? Model.failureKind(failure) : ""

  // Registers the next free finger: reads what the reader holds, then starts.
  function begin() {
    if (busy) return
    // A cancelled helper that pkexec made root ends in its own time, and a
    // status read being stopped has lines still in the pipe: begin once
    // either has gone.
    if (run.running || statusProc.running) {
      pendingBegin = true
      return
    }
    pendingBegin = false
    phase = "idle"
    stage = 0
    stages = 0
    hint = ""
    failure = ""
    dismissed = false
    pendingStart = true
    pendingEnrolled = []
    statusProc.running = true
  }

  function ready() {
    if (!pendingStart) return
    pendingStart = false
    enrolled = pendingEnrolled
    start()
  }

  function start() {
    if (run.running) return
    finger = Model.suggestFinger(enrolled)
    if (finger === "") {
      phase = "full"
      return
    }
    cancelling = false
    phase = demo ? "setup" : "auth"
    var command = demo ? [helper, demoFails ? "demo-fail" : "demo", finger] : ["pkexec", helper, "enroll", finger]
    // The polkit agent labels the prompt for this exact command line with the
    // reason. The helper's stderr, and pkexec's own, is the log of this run.
    run.command = ["bash", "-c", 'mkdir -p "${0%/*}"; [[ -z $1 ]] || hexciri-shell -q hexciri.polkit expect "$1" "$2"; shift 2; exec "$@" 2>"$0"',
      logPath, demo ? "" : helper + " enroll " + finger, reason].concat(command)
    run.running = true
  }

  function cancel() {
    if (run.running) {
      cancelling = true
      // The line reaches a helper pkexec has made root; the signal reaches
      // pkexec itself while it still waits for authorization.
      run.write("cancel\n")
      run.running = false
    }
    stopped.stop()
    pendingStart = false
    pendingBegin = false
    statusProc.running = false
    phase = "idle"
    hint = ""
  }

  function fail(code) {
    // The first reason is the one that counts.
    if (phase === "done" || phase === "failed") return
    failure = code
    phase = "failed"
  }

  function handle(line) {
    if (cancelling) return
    var event = Model.parseEvent(line)
    if (!event) return
    switch (event.kind) {
    case "step":
      phase = event.value === "packages" || event.value === "sensor" ? "setup" : event.value
      hint = ""
      break
    case "scan":
      scanType = event.value
      break
    case "stages":
      stages = event.value
      break
    case "stage":
      stage = event.value
      hint = ""
      break
    case "retry":
      hint = event.value
      break
    case "enrolled":
    case "matched":
      hint = ""
      break
    case "done":
      phase = "done"
      break
    case "fail":
      stopped.stop()
      fail(event.value)
      break
    }
  }

  Process {
    id: run
    stdinEnabled: true
    stdout: SplitParser { onRead: function(line) { root.handle(line) } }
    onExited: function(exitCode) {
      if (root.cancelling) {
        root.cancelling = false
        if (root.pendingBegin) root.begin()
        return
      }
      if (exitCode === 0 || root.phase === "done" || root.phase === "failed") return
      // pkexec: 126 is a dismissed prompt, 127 a refused one.
      if (exitCode === 126 && root.phase === "auth") {
        root.phase = "idle"
        root.dismissed = true
      } else if (exitCode === 127 && root.phase === "auth") {
        root.fail("denied")
      } else {
        stopped.restart()
      }
    }
  }

  // The exit can beat the helper's last line through the pipe. Give the
  // reason it printed a moment to land before calling the stop unexplained,
  // since that opens the log and closes the panel.
  Timer {
    id: stopped
    interval: 400
    onTriggered: root.fail("stopped")
  }

  Process {
    id: statusProc
    command: [root.helper, "status"]
    stdout: SplitParser {
      onRead: function(line) {
        var event = Model.parseEvent(line)
        if (!event || !root.pendingStart) return
        if (event.kind === "scan") root.scanType = event.value
        else if (event.kind === "finger") root.pendingEnrolled = root.pendingEnrolled.concat([event.value])
        else if (event.kind === "ready") root.ready()
      }
    }
    // A status that never said ready (the helper is missing, say) still goes
    // on to the run, whose own failure is the one worth reporting.
    onExited: {
      if (root.pendingBegin) root.begin()
      else root.ready()
    }
  }
}
HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_ENROLLMENT_QML

install_new_file "shell/plugins/panels/fingerprint/EnrollmentModel.js" 644 <<'HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_ENROLLMENTMODEL_JS'
// What hexciri-setup-security-fingerprint-enroll says, as the panel reads it.
// The helper runs as root and its lines cross a pipe, so every value is
// checked against what the panel knows how to draw before it is used.

// The order fingers are registered in: the index fingers, then outward.
var FINGERS = ["right-index-finger", "left-index-finger", "right-thumb", "left-thumb", "right-middle-finger",
  "left-middle-finger", "right-ring-finger", "left-ring-finger", "right-little-finger", "left-little-finger"]
var STEPS = ["packages", "sensor", "enroll", "verify", "secure"]
var HINTS = ["short", "center", "lift", "fast", "again", "nomatch"]
// Failures one line on the panel explains.
var PLAIN_FAILURES = ["no-reader", "duplicate", "full", "disconnected", "enroll", "no-match", "denied"]
var MAX_STAGES = 100

// One line of the helper's output as { kind, value }, or null for a line the
// panel has no use for.
function parseEvent(line) {
  var parts = String(line || "").trim().split(" ")
  var kind = parts[0]
  var value = parts.length > 1 ? parts[1] : ""
  var count = /^[0-9]+$/.test(value) ? parseInt(value, 10) : 0
  // An event is its name alone or its name and one value, nothing more.
  var bare = ["enrolled", "matched", "done", "ready"].indexOf(kind) !== -1
  if (parts.length !== (bare ? 1 : 2)) return null
  switch (kind) {
  case "step":
    return STEPS.indexOf(value) !== -1 ? { kind: kind, value: value } : null
  case "scan":
    return { kind: kind, value: value === "press" || value === "swipe" ? value : "" }
  case "stages":
  case "stage":
    return count > 0 && count <= MAX_STAGES ? { kind: kind, value: count } : null
  case "retry":
    return { kind: kind, value: HINTS.indexOf(value) !== -1 ? value : "again" }
  case "fail":
    return /^[a-z][a-z-]*$/.test(value) ? { kind: kind, value: value } : null
  case "finger":
    return FINGERS.indexOf(value) !== -1 ? { kind: kind, value: value } : null
  case "enrolled":
  case "matched":
  case "done":
  case "ready":
    return { kind: kind, value: "" }
  }
  return null
}

// How a failure is shown: "line" for one the status line explains, "terminal"
// for a reader its platform keeps off until the owner agrees (the terminal
// setup explains and asks), and "log" for everything else, which opens what
// the commands said.
function failureKind(code) {
  if (PLAIN_FAILURES.indexOf(code) !== -1) return "line"
  if (code === "platform") return "terminal"
  return "log"
}

// The share of the print to light, 0 to 1.
function progress(phase, stage, stages) {
  if (phase === "verify" || phase === "secure" || phase === "done") return 1
  if (phase !== "enroll") return 0
  // Until the reader says how many touches it wants, close in on full.
  if (stages <= 0) return 1 - Math.pow(0.85, stage)
  return Math.min(0.96, stage / stages)
}

// The next finger to register, or "" once the reader holds all ten.
function suggestFinger(enrolled) {
  for (var i = 0; i < FINGERS.length; i++)
    if (enrolled.indexOf(FINGERS[i]) === -1) return FINGERS[i]
  return ""
}

if (typeof module !== "undefined") {
  module.exports = {
    FINGERS: FINGERS,
    STEPS: STEPS,
    parseEvent: parseEvent,
    failureKind: failureKind,
    progress: progress,
    suggestFinger: suggestFinger
  }
}
HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_ENROLLMENTMODEL_JS

install_new_file "shell/plugins/panels/fingerprint/manifest.json" 644 <<'HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_MANIFEST_JSON'
{
  "schemaVersion": 1,
  "id": "hexciri.fingerprint",
  "name": "Fingerprint",
  "version": "1.0.0",
  "author": "Hexciri",
  "description": "Full-screen fingerprint setup. Summon with: hexciri-shell shell summon hexciri.fingerprint",
  "kinds": [
    "panel"
  ],
  "entryPoints": {
    "panel": "Panel.qml"
  }
}
HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_MANIFEST_JSON


# --- 2. Setup script: summon the panel on the desktop ---
# Upstream preamble, renamed. --terminal (or a session whose shell does
# not answer) runs the terminal flow in place; with the panel
# unavailable and no terminal to ask on, open one for itself.
step "Fingerprint panel: setup summons the panel"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 97 setup summon edit failed"; }
import sys

root = sys.argv[1]
SETUP_REL = "bin/hexciri-setup-security-fingerprint"
try:
    with open(root + "/" + SETUP_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (setup summon)" % SETUP_REL)
    sys.exit(0)

OLD = "set -e\n\n\nsetup_sddm_config() {"
NEW = """set -e

# On the desktop the setup is the full-screen fingerprint panel, which does
# all of this in the background behind one authorization prompt. --terminal,
# or a session whose shell doesn't answer (SSH, a console), runs it right here.
# The menu and the first-run invitation start this with no terminal, so with
# the panel unavailable (its plugin disabled, say) it opens one for itself.
if [[ ${1:-} != "--terminal" ]]; then
  if [[ $(hexciri-shell shell summon hexciri.fingerprint 2>/dev/null) == "ok" ]]; then
    exit 0
  elif [[ ! -t 0 ]]; then
    exec hexciri-launch-floating-terminal-with-presentation "hexciri-setup-security-fingerprint --terminal"
  fi
fi

setup_sddm_config() {"""
if "hexciri-shell shell summon hexciri.fingerprint" in s:
    print("setup: panel summon already present, skipping")
elif s.count(OLD) != 1:
    print("ERROR: setup summon anchor not found exactly once in %s (count %d)" % (SETUP_REL, s.count(OLD)), file=sys.stderr)
    sys.exit(1)
else:
    s = s.replace(OLD, NEW, 1)
    with open(root + "/" + SETUP_REL, "w") as f:
        f.write(s)
    print("patched: setup summons the fingerprint panel on the desktop")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. Menu: the Fingerprint row calls the setup directly ---
# The panel does the summoning now; wrapping it in a floating terminal
# would show a terminal behind the panel.
step "Fingerprint panel: menu row calls the setup directly"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 97 menu edit failed"; }
import json
import re
import sys

fork = sys.argv[1]
menu = fork + "/default/hexciri/hexciri-menu.jsonc"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


TARGET_KEY = "setup.security.fingerprint"
OLD_ACTION = "hexciri-launch-floating-terminal-with-presentation hexciri-setup-security-fingerprint"
NEW_ACTION = "hexciri-setup-security-fingerprint"

try:
    with open(menu) as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output" % menu)


def key_index(key):
    hits = [i for i, l in enumerate(lines) if ('"%s":' % key) in l]
    if len(hits) > 1:
        _die('menu key "%s" occurs %d times, refusing to guess' % (key, len(hits)))
    return hits[0] if hits else None


tgt = key_index(TARGET_KEY)
if tgt is None:
    _die('target row "setup.security.fingerprint" not found in menu jsonc')
tgt_line = lines[tgt]
if '"label":"Fingerprint"' not in tgt_line:
    _die('target row is not the Fingerprint row: %r' % tgt_line)
if '"when":"hexciri-hw-fingerprint"' not in tgt_line:
    _die('target row when-guard changed: %r' % tgt_line)
if NEW_ACTION in tgt_line and OLD_ACTION not in tgt_line:
    print("menu: Fingerprint row already calls the setup directly, skipping")
elif OLD_ACTION not in tgt_line:
    _die('target row action changed: %r' % tgt_line)
else:
    lines[tgt] = tgt_line.replace(OLD_ACTION, NEW_ACTION, 1)
    with open(menu, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("patched: Fingerprint menu row calls hexciri-setup-security-fingerprint directly")

# --- validation: the jsonc must still parse exactly like the shell parses
# it (patch 02's check). One bad row empties the whole Super+Alt+Space menu.
with open(menu) as f:
    raw = f.read()
stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', raw, flags=re.M)
stripped = re.sub(r',(\s*[\}\]])', r'\1', stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("menu jsonc does not parse, shell would show an empty menu: %s" % e)
for r in ("apps", "appearance", "trigger", "setup", "install", "remove",
          "update", "learn", "system"):
    if r not in parsed:
        _die("menu jsonc missing root entry %s, shell would show an empty menu" % r)
row = parsed.get(TARGET_KEY)
if row is None:
    _die("menu jsonc missing row %s" % TARGET_KEY)
if row.get("label") != "Fingerprint":
    _die("fingerprint row label is %r, want 'Fingerprint'" % row.get("label"))
if row.get("action") != NEW_ACTION:
    _die("fingerprint row action is %r, want %r" % (row.get("action"), NEW_ACTION))
if raw.count('"%s":' % TARGET_KEY) != 1:
    _die('menu key "%s" occurs %d times in the file'
         % (TARGET_KEY, raw.count('"%s":' % TARGET_KEY)))
print("menu jsonc parses (%d entries, 9 root entries, setup.security.fingerprint action %s)"
      % (len(parsed), NEW_ACTION))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. i18n: fingerprint.* keys the panel reads ---
step "Fingerprint panel: i18n keys"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 97 shell.json edit failed"; }
import json
import sys

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"
ANCHOR = '  "agents.windowWeekly": "Weekly",'
KEYS = '''  "fingerprint.allEnrolled": "All ten fingers are registered",
  "fingerprint.authorize": "Set up fingerprint authentication",
  "fingerprint.done": "Fingerprint registered",
  "fingerprint.failDenied": "Authorization was refused",
  "fingerprint.failDisconnected": "The reader was disconnected",
  "fingerprint.failDuplicate": "That finger is already registered",
  "fingerprint.failEnroll": "The scan stopped before it finished",
  "fingerprint.failFull": "The reader has no room for another fingerprint",
  "fingerprint.failNoMatch": "The new fingerprint didn't verify, so nothing else was changed",
  "fingerprint.failNoReader": "No fingerprint reader found",
  "fingerprint.failStopped": "Fingerprint setup stopped unexpectedly",
  "fingerprint.preparing": "Getting the reader ready",
  "fingerprint.retryAgain": "That one didn't read, try again",
  "fingerprint.retryCenter": "Not centered: use the middle of the sensor",
  "fingerprint.retryFast": "Too fast, try again",
  "fingerprint.retryLift": "Lift your finger off the sensor, then try again",
  "fingerprint.retryNoMatch": "No match, try again",
  "fingerprint.retryShort": "Too short, try again",
  "fingerprint.secure": "Securing your system",
  "fingerprint.swipe": "Swipe across the sensor",
  "fingerprint.swipeAgain": "Swipe again",
  "fingerprint.touch": "Touch the sensor",
  "fingerprint.touchAgain": "Lift and touch again",
  "fingerprint.verifySwipe": "Swipe once more to verify",
  "fingerprint.verifyTouch": "Touch once more to verify",'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
if '"fingerprint.allEnrolled"' in text and '"fingerprint.verifyTouch"' in text:
    print("i18n: fingerprint.* keys already present, skipping")
else:
    if text.count(ANCHOR) != 1:
        _die("i18n anchor occurs %d times, want exactly 1" % text.count(ANCHOR))
    text = text.replace(ANCHOR, ANCHOR + "\n" + KEYS, 1)
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (24 fingerprint.* keys)" % target)
try:
    parsed = json.loads(text)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("shell.json does not parse after edit: %s" % e)
missing = [k for k in ("fingerprint.allEnrolled", "fingerprint.authorize",
                       "fingerprint.done", "fingerprint.failNoReader",
                       "fingerprint.touch", "fingerprint.verifyTouch")
           if k not in parsed]
if missing:
    _die("shell.json missing fingerprint keys after edit: %s" % ", ".join(missing))
print("shell.json parses (%d keys, fingerprint.* present)" % len(parsed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 5. Plugins README: catalog row + Fingerprint section ---
step "Fingerprint panel: plugins README"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 97 plugins README edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/README.md"
ROW_OLD = "| Lock screen   | `hexciri.lock`            | `service`               | `lock/Service.qml`                    |"
ROW_NEW = ROW_OLD + "\n| Fingerprint   | `hexciri.fingerprint`     | `panel`                 | `panels/fingerprint/Panel.qml`        |"
SECTION_OLD = "## Polkit agent"
SECTION_NEW = """## Fingerprint

Full-screen fingerprint setup, summoned by `hexciri-setup-security-fingerprint`: a fingerprint on a darkened scrim whose ridges light up as the touches come in, over one status line. It opens and signs off on a scratchy transmission. The panel registers the next free finger by running `hexciri-setup-security-fingerprint-enroll` through `pkexec`, which installs the packages, enrolls, asks for a verifying touch and sets up PAM for sudo, polkit and the lock screen, printing one event per line; `EnrollmentModel.js` validates those lines. A failure one line can't explain closes the panel and opens the run's log (`~/.local/state/hexciri/fingerprint.log`) in a floating terminal, and a reader its platform keeps off hands over to `hexciri-setup-security-fingerprint --terminal`. Summon it with `{"demo": true}` or `{"demo": "fail"}` to look at it without touching root or the reader.

## Polkit agent"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
if "`hexciri.fingerprint`" in text and "## Fingerprint" in text:
    print("plugins README: fingerprint row + section already present, skipping")
else:
    if text.count(ROW_OLD) != 1:
        _die("plugins README lock row anchor occurs %d times, want exactly 1" % text.count(ROW_OLD))
    text = text.replace(ROW_OLD, ROW_NEW, 1)
    applied += 1
    if text.count(SECTION_OLD) != 1:
        _die("plugins README Polkit section anchor occurs %d times, want exactly 1" % text.count(SECTION_OLD))
    text = text.replace(SECTION_OLD, SECTION_NEW, 1)
    applied += 1
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (catalog row + Fingerprint section)" % target)
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation: syntax + panel event model ---
bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint-enroll" || die "bash -n failed on bin/hexciri-setup-security-fingerprint-enroll"
bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint" || die "bash -n failed on bin/hexciri-setup-security-fingerprint"
python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$FORK_OUT/shell/plugins/panels/fingerprint/manifest.json" || die "manifest.json invalid: shell/plugins/panels/fingerprint/manifest.json"
python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$FORK_OUT/default/i18n/en/shell.json" || die "JSON invalid after edit: default/i18n/en/shell.json"
# EnrollmentModel.js: node --check plus the upstream panel-test assertions
# (test/shell.d/fingerprint-panel-test.sh) run inline; node is present in
# the build VM, qmllint is not (the QML gets a brace-balance check below
# and its real check is the live panel on Devi's PC).
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/panels/fingerprint/EnrollmentModel.js" || die "node --check failed on EnrollmentModel.js"
  NODE_OK=1
else
  warn "node not found, skipping EnrollmentModel.js checks"
  NODE_OK=0
fi
if [ "$NODE_OK" = "1" ]; then
  node -e '
const m = require(process.argv[1]);
const eq = (a, b, w) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(w + ": got " + JSON.stringify(a) + ", want " + JSON.stringify(b)); };
const ok = (c, w) => { if (!c) throw new Error(w); };
eq(m.parseEvent("stage 4"), {kind:"stage",value:4}, "a touch is a count");
eq(m.parseEvent("stage 4000"), null, "a count beyond any reader is dropped");
eq(m.parseEvent("stage -1"), null, "a negative count is dropped");
eq(m.parseEvent("stages 12abc"), null, "a count with trailing text is dropped");
eq(m.parseEvent("step <img src=x>"), null, "an unknown step is dropped");
eq(m.parseEvent("finger nose"), null, "an unknown finger is dropped");
eq(m.parseEvent("Using device /net/reactivated/Fprint/Device/0"), null, "tool chatter is dropped");
eq(m.parseEvent("stage 4 5"), null, "an event with more than its one value is dropped");
eq(m.parseEvent("done already"), null, "a bare event with a value is dropped");
eq(m.parseEvent("fail"), null, "a failure with no reason is dropped");
eq(m.parseEvent("fail <b>"), null, "a failure reason that is not a code is dropped");
eq(m.parseEvent("retry sideways").value, "again", "an unknown retry reason reads as a plain retry");
eq(m.parseEvent("scan sideways").value, "", "an unknown scan type names neither touch nor swipe");
eq(m.failureKind("no-match"), "line", "a failed verify is explained on the panel");
eq(m.failureKind("packages"), "log", "a failed install opens the log");
eq(m.failureKind("stopped"), "log", "an unexpected stop opens the log");
eq(m.failureKind("something-new"), "log", "a failure the panel has no sentence for opens the log");
eq(m.failureKind("platform"), "terminal", "a reader its platform keeps off goes to the terminal setup");
eq(m.progress("enroll", 6, 12), 0.5, "the print fills with the touches");
ok(m.progress("enroll", 12, 12) < 1, "the print is only full once enrollment completes");
ok(m.progress("enroll", 3, 0) > m.progress("enroll", 2, 0) && m.progress("enroll", 50, 0) < 1, "a reader that gives no count still fills, without ever reading as done");
eq(m.progress("verify", 0, 0), 1, "the print is full while verifying");
eq(m.suggestFinger([]), "right-index-finger", "the first finger is the right index");
eq(m.suggestFinger(["right-index-finger"]), "left-index-finger", "an enrolled finger is passed over");
eq(m.suggestFinger(m.FINGERS), "", "ten enrolled fingers leave none to register");
console.log("fingerprint panel event model: 26 assertions passed");
' "$FORK_OUT/shell/plugins/panels/fingerprint/EnrollmentModel.js" || die "EnrollmentModel.js assertions failed"
fi
# QML brace-balance smoke check (no qmllint in this VM): strip // and /* */
# comments and double-quoted strings, then {} () [] must balance per file.
python3 - "$FORK_OUT" <<'PY' || die "QML balance check failed"
import re
import sys

root = sys.argv[1]
files = ["shell/plugins/panels/fingerprint/Panel.qml",
         "shell/plugins/panels/fingerprint/EnrollView.qml",
         "shell/plugins/panels/fingerprint/Enrollment.qml"]
for rel in files:
    with open(root + "/" + rel, encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//[^\n]*", "", text)
    text = re.sub(r'"(?:\\.|[^"\\])*"', '""', text)
    text = re.sub(r"'(?:\\.|[^'\\])*'", "''", text)
    for a, b in (("{", "}"), ("(", ")"), ("[", "]")):
        if text.count(a) != text.count(b):
            print("ERROR: %s: unbalanced %s/%s (%d vs %d)" % (rel, a, b, text.count(a), text.count(b)), file=sys.stderr)
            sys.exit(1)
print("QML balance check passed (%d files)" % len(files))
PY

printf 'fingerprint panel patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  fingerprint panel: full-screen setup panel + enroll backend (PR #20337 panel slice; PAM slice was patch 40)"
