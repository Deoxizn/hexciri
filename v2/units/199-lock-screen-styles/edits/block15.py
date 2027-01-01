#!/usr/bin/env python3
"""Unit 199 block15: Upstream #26104 — hide lock screen fingerprint error when laptop lid is closed.

Uses hexciri-hw-laptop-closed (logind-first via #24444) and preserves
fingerprintLockGeneration checks added by earlier lock hardening units.
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26104), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#26104)")


patch_file(
    "shell/plugins/lock/FingerprintModel.js",
    [
        (
            """// Resume-time misses stay at the first tier while fprintd restarts.""",
            """// fprintd answered cleanly that zero devices are currently exposed (such as a
// built-in reader withdrawn while the laptop lid is shut), distinct from a
// transient D-Bus activation failure or timeout.
function isNoDevicesProbe(text) {
  return /\\bno devices available\\b/i.test(String(text || ""))
}

// Resume-time misses stay at the first tier while fprintd restarts.""",
        ),
        (
            """    classifyProbe: classifyProbe,
    inResumeGrace: inResumeGrace,""",
            """    classifyProbe: classifyProbe,
    isNoDevicesProbe: isNoDevicesProbe,
    inResumeGrace: inResumeGrace,""",
        ),
    ],
    "function isNoDevicesProbe(",
)

patch_file(
    "shell/plugins/lock/Service.qml",
    [
        (
            """  readonly property bool fingerprintMonitoring: lockRequested && fingerprintConfigured
  property bool passwordPamConfigured: false
  property int fingerprintLockGeneration: 0
  property bool fingerprintChoiceChecked: false
  property bool fingerprintConfigured: false""",
            """  readonly property bool fingerprintMonitoring: lockRequested && fingerprintConfigured && !fingerprintLidHidden
  property bool passwordPamConfigured: false
  property int fingerprintLockGeneration: 0
  property bool fingerprintChoiceChecked: false
  property bool fingerprintConfigured: false
  // Lid shut right now (clamshell mode). A built-in reader hidden behind a
  // closed lid is expected to be absent rather than broken, while an external
  // USB reader stays usable whenever fprintd can still reach it.
  property bool laptopClosed: false
  property bool fingerprintProbeNoDevices: false
  property bool fingerprintLidHidden: false""",
        ),
        (
            """  readonly property bool fingerprintUnavailable: FingerprintModel.isUnavailable(fingerprintProbeStreak) || (fingerprintConfigured && (!fingerprintAttemptReachedDevice || fingerprintAttemptFastError) && FingerprintModel.isUnavailable(fingerprintUnreachedStreak))
  // True once pam_fprintd confirms the reader is armed and listening.
  readonly property bool fingerprintReady: fingerprintConfigured && !fingerprintUnavailable && fingerprintAuthenticating && fingerprintAttemptReachedDevice && !fingerprintAttemptFastError""",
            """  // A reader absent while the laptop lid is closed is expected clamshell
  // behaviour, not a broken sensor.
  readonly property bool fingerprintUnavailable: !fingerprintLidHidden && (FingerprintModel.isUnavailable(fingerprintProbeStreak) || (fingerprintConfigured && (!fingerprintAttemptReachedDevice || fingerprintAttemptFastError) && FingerprintModel.isUnavailable(fingerprintUnreachedStreak)))
  readonly property bool showFingerprint: !fingerprintLidHidden && (fingerprintConfigured || fingerprintUnavailable)
  // True once pam_fprintd confirms the reader is armed and listening.
  readonly property bool fingerprintReady: !fingerprintLidHidden && fingerprintConfigured && !fingerprintUnavailable && fingerprintAuthenticating && fingerprintAttemptReachedDevice && !fingerprintAttemptFastError""",
        ),
        (
            "  function refreshFingerprintStatus() {",
            """  function refreshLaptopClosed() {
    if (laptopClosedProc.running) {
      laptopClosedProc.recheck = true
    } else {
      laptopClosedProc.running = true
    }
  }

  function hideFingerprintForClosedLid() {
    if (!fingerprintLidHidden) logEvent("fingerprint-hidden: lid-closed")
    fingerprintLidHidden = true
    fingerprintProbeStreak = 0
    fingerprintUnreachedStreak = 0
    fingerprintRecheckTimer.stop()
    fingerprintRetryTimer.stop()
    fingerprintReachTimer.stop()
    clearFingerprintScan()
    clearFingerprintReject()
    fingerprintAuthenticating = false
    if (fingerprintPam.active) fingerprintPam.abort()
  }

  function applyLaptopClosed(closed) {
    var wasClosed = laptopClosed
    laptopClosed = !!closed

    if (laptopClosed) {
      if (!fingerprintReady) {
        if (fingerprintProbeNoDevices
            || FingerprintModel.isUnavailable(fingerprintProbeStreak)
            || FingerprintModel.isUnavailable(fingerprintUnreachedStreak)) {
          hideFingerprintForClosedLid()
        } else if (!wasClosed && fingerprintUnreachedStreak > 0 && !fingerprintRecheckTimer.running && (lockRequested || previewVisible)) {
          refreshFingerprintStatus()
        }
      }
      return
    }

    if (!wasClosed) return
    fingerprintLidHidden = false
    if (lockRequested || previewVisible) {
      fingerprintProbeNoDevices = false
      refreshFingerprintStatus()
      if (lockRequested && !fingerprintRetryTimer.running) startFingerprint()
    }
  }

  function refreshFingerprintStatus() {""",
        ),
        (
            """    var status = FingerprintModel.classifyProbe(text)
    if (status === "unknown") {
      if (fingerprintConfigured) {
        if (firstProbe && lockRequested && !fingerprintRetryTimer.running) startFingerprint()
        return
      }
      fingerprintProbeStreak += 1
      if (lockRequested) {
        fingerprintRecheckTimer.interval = FingerprintModel.retryDelayMs(fingerprintProbeStreak)
        fingerprintRecheckTimer.restart()
      }
      return
    }
    fingerprintProbeStreak = 0""",
            """    var status = FingerprintModel.classifyProbe(text)
    if (status === "unknown") {
      var noDevices = FingerprintModel.isNoDevicesProbe(text)
      fingerprintProbeNoDevices = noDevices
      if (noDevices && laptopClosed) {
        if (!fingerprintReady) hideFingerprintForClosedLid()
        return
      }
      if (!laptopClosed) refreshLaptopClosed()
      if (fingerprintConfigured) {
        if (firstProbe && lockRequested && !fingerprintRetryTimer.running) startFingerprint()
        return
      }
      fingerprintProbeStreak += 1
      if (laptopClosed && !fingerprintReady && FingerprintModel.isUnavailable(fingerprintProbeStreak)) {
        hideFingerprintForClosedLid()
        return
      }
      if (lockRequested) {
        fingerprintRecheckTimer.interval = FingerprintModel.retryDelayMs(fingerprintProbeStreak)
        fingerprintRecheckTimer.restart()
      }
      return
    }
    fingerprintProbeNoDevices = false
    fingerprintLidHidden = false
    fingerprintProbeStreak = 0""",
        ),
        (
            """    fingerprintResumedAtMs = 0
    fingerprintProbeStreak = 0
    fingerprintPaused = false""",
            """    fingerprintResumedAtMs = 0
    fingerprintProbeStreak = 0
    fingerprintProbeNoDevices = false
    fingerprintLidHidden = false
    fingerprintPaused = false""",
        ),
        (
            """    Qt.callLater(function() {
      root.refreshBackground()
      root.refreshFingerprintStatus()""",
            """    Qt.callLater(function() {
      root.refreshBackground()
      root.refreshLaptopClosed()
      root.refreshFingerprintStatus()""",
        ),
        (
            """    if (lockRequested) {
      armBlankTimer(delayMs)
      wakeCommitTick += 1""",
            """    if (lockRequested) {
      armBlankTimer(delayMs)
      if (laptopClosed) {
        refreshLaptopClosed()
        if (fingerprintLidHidden) refreshFingerprintStatus()
      }
      wakeCommitTick += 1""",
        ),
        (
            "    if (lockRequested && fingerprintConfigured && !fingerprintAuthenticating) fingerprintRetryTimer.restart()",
            "    if (lockRequested && fingerprintConfigured && !fingerprintAuthenticating && !fingerprintLidHidden) fingerprintRetryTimer.restart()",
        ),
        (
            "    if (!lockRequested || !sessionLock.secure || !fingerprintChoiceChecked || !fingerprintConfigured || fingerprintPaused) return",
            "    if (!lockRequested || !sessionLock.secure || !fingerprintChoiceChecked || !fingerprintConfigured || fingerprintPaused || fingerprintLidHidden) return",
        ),
        (
            """    fingerprintAttemptReachedDevice = true
    fingerprintAttemptPromptedAtMs = Date.now()
    fingerprintReachTimer.stop()""",
            """    fingerprintAttemptReachedDevice = true
    fingerprintAttemptPromptedAtMs = Date.now()
    fingerprintProbeNoDevices = false
    fingerprintLidHidden = false
    fingerprintReachTimer.stop()""",
        ),
        (
            """    var previousStreak = fingerprintUnreachedStreak
    var inGrace = FingerprintModel.inResumeGrace(now, fingerprintResumedAtMs)
    fingerprintUnreachedStreak = FingerprintModel.nextStreak(previousStreak, usableAttempt, inGrace)""",
            """    var previousStreak = fingerprintUnreachedStreak
    var inGrace = FingerprintModel.inResumeGrace(now, fingerprintResumedAtMs)
    var nextStreak = FingerprintModel.nextStreak(previousStreak, usableAttempt, inGrace)
    if (!usableAttempt) {
      if (laptopClosed) {
        if (fingerprintProbeNoDevices || FingerprintModel.isUnavailable(nextStreak)) {
          hideFingerprintForClosedLid()
          return
        }
        // Check fprintd while closed: "No devices available" hides at once,
        // while a transient error on an external reader can still recover.
        refreshFingerprintStatus()
      } else {
        refreshLaptopClosed()
      }
    }
    fingerprintUnreachedStreak = nextStreak""",
        ),
        (
            """        fingerprintConfigured: root.fingerprintConfigured || root.fingerprintUnavailable
        fingerprintReady: root.fingerprintReady
        fingerprintUnavailable: root.fingerprintUnavailable""",
            """        fingerprintConfigured: root.showFingerprint
        fingerprintReady: root.fingerprintReady
        fingerprintUnavailable: root.fingerprintUnavailable""",
        ),
        (
            """      fingerprintConfigured: root.fingerprintConfigured || root.fingerprintUnavailable
      fingerprintReady: true
      fingerprintUnavailable: root.fingerprintUnavailable""",
            """      fingerprintConfigured: root.showFingerprint
      fingerprintReady: true
      fingerprintUnavailable: root.fingerprintUnavailable""",
        ),
        (
            """  // Keep fprintd errors distinguishable from an explicit empty enrollment.
  Process {
    id: fingerprintCheckProc""",
            """  // Track one recheck if another trigger arrives mid-check so a lid edge is never dropped.
  Process {
    id: laptopClosedProc
    property bool recheck: false
    command: ["hexciri-hw-laptop-closed"]
    onExited: function(exitCode) {
      if (recheck) {
        recheck = false
        running = true
        return
      }
      root.applyLaptopClosed(exitCode === 0)
    }
  }

  // Keep fprintd errors distinguishable from an explicit empty enrollment.
  Process {
    id: fingerprintCheckProc""",
        ),
    ],
    "id: laptopClosedProc",
)
