#!/usr/bin/env python3
"""Unit 199 block14: Upstream #19052 — cancel desktop Polkit requests when locking."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

gate = fork / "shell/plugins/polkit/AuthenticationGate.qml"
gate_content = """import QtQuick

QtObject {
  property bool blocked: true
  property var flow: null
  property var activeFlow: null

  signal rejected()

  function pending(request) {
    return request && !request.isCompleted && !request.isCancelled
  }

  function rejectBlockedRequest() {
    var current = flow
    var previous = activeFlow
    var overlap = pending(current) && pending(previous) && current !== previous
    if (!blocked && !overlap) {
      activeFlow = pending(current) ? current : null
      return false
    }
    activeFlow = null
    // Quickshell exposes only the newest request. Reject overlapping requests
    // before an older completion can discard that flow without canceling it.
    // Cancel the current flow first: completion clears Quickshell's active flow.
    if (pending(current)) current.cancelAuthenticationRequest()
    if (previous !== current && pending(previous)) previous.cancelAuthenticationRequest()
    rejected()
    return true
  }

  onBlockedChanged: {
    if (blocked) rejectBlockedRequest()
  }
  // A native flow can arrive while already blocked. Defer until Quickshell
  // has connected its completion handler; beginFlow also checks synchronously.
  onFlowChanged: Qt.callLater(rejectBlockedRequest)
}
"""
if not gate.exists() or gate.read_text(encoding="utf-8") != gate_content:
    gate.write_text(gate_content, encoding="utf-8")
    print("patched: shell/plugins/polkit/AuthenticationGate.qml (#19052)")
else:
    print("shell/plugins/polkit/AuthenticationGate.qml: already patched (#19052), skipping")


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#19052), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#19052)")


patch_file(
    "shell/services/AuthServiceStore.js",
    [
        (
            "function put(id, service) {\n"
            '  var key = String(id || "")\n'
            "  if (!key || !service) return\n"
            "  trustedIds[key] = true\n"
            '  if (services[key] && services[key] !== service && typeof services[key].destroy === "function")\n'
            "    services[key].destroy()\n"
            "  services[key] = service\n"
            "}\n",
            "function put(id, service) {\n"
            '  var key = String(id || "")\n'
            "  if (!key || !service) return\n"
            "  if (services[key] === service) return\n"
            "  trustedIds[key] = true\n"
            "  if (services[key]) destroy(key)\n"
            "  services[key] = service\n"
            "  watchLock(service, true)\n"
            "  syncPolkitLock()\n"
            "}\n\n"
            "function isLock(service) {\n"
            '  return service && typeof service.currentlyLocked === "function"\n'
            '    && "strandedLockResolved" in service\n'
            "}\n\n"
            "function watchLock(service, watching) {\n"
            "  if (!isLock(service)) return\n"
            "  // Use the existing lock contract so already-created lock clones work too.\n"
            '  var signals = ["lockRequestedChanged", "lockedChanged", "strandedLockChanged", "strandedLockResolvedChanged"]\n'
            "  for (var i = 0; i < signals.length; i++) {\n"
            "    if (watching) service[signals[i]].connect(syncPolkitLock)\n"
            "    else service[signals[i]].disconnect(syncPolkitLock)\n"
            "  }\n"
            "}\n\n"
            "// Coordinate only the privately retained authentication services. No shared\n"
            "// singleton or host property may expose the lock or its credentials to plugins.\n"
            "function syncPolkitLock() {\n"
            "  var keys = ids()\n"
            "  var hasLock = false\n"
            "  var blocked = false\n"
            "  for (var i = 0; i < keys.length; i++) {\n"
            "    var service = services[keys[i]]\n"
            "    if (!isLock(service)) continue\n"
            "    hasLock = true\n"
            "    blocked = blocked || !service.strandedLockResolved || service.strandedLock || service.currentlyLocked()\n"
            "  }\n"
            "  for (var j = 0; j < keys.length; j++) {\n"
            "    var agent = services[keys[j]]\n"
            '    if ("authenticationBlocked" in agent)\n'
            "      agent.authenticationBlocked = !hasLock || blocked\n"
            "  }\n"
            "}\n",
        ),
        (
            "function destroy(id) {\n"
            '  var key = String(id || "")\n'
            "  var service = services[key]\n"
            '  if (service && typeof service.destroy === "function") service.destroy()\n'
            "  delete services[key]\n"
            "}\n",
            "function destroy(id) {\n"
            '  var key = String(id || "")\n'
            "  var service = services[key]\n"
            "  watchLock(service, false)\n"
            "  delete services[key]\n"
            "  syncPolkitLock()\n"
            '  if (service && typeof service.destroy === "function") service.destroy()\n'
            "}\n",
        ),
    ],
    "function syncPolkitLock(",
)

patch_file(
    "shell/plugins/polkit/PolkitAgent.qml",
    [
        (
            '  readonly property bool dialogVisible: polkitAgent.isActive || driveDevice !== "" || closing\n',
            "  // The private authentication store opens this only after lock discovery.\n"
            "  // Keep the agent registered so locked-session requests are rejected here.\n"
            "  property alias authenticationBlocked: authenticationGate.blocked\n"
            '  readonly property bool dialogVisible: (polkitAgent.isActive && !authenticationBlocked && !closing) || driveDevice !== ""\n',
        ),
        (
            "  function syncFromFlow() {\n"
            "    var flow = polkitAgent.flow\n"
            "    if (!flow) return\n",
            "  function syncFromFlow() {\n"
            "    var flow = polkitAgent.flow\n"
            '    if (!flow || authenticationBlocked || driveDevice !== "") return\n',
        ),
        (
            "  function beginFlow() {\n",
            "  function beginFlow() {\n"
            "    if (rejectBlockedRequest()) return\n",
        ),
        (
            "    var flow = polkitAgent.flow\n"
            "    if (!flow || !flow.isResponseRequired) return\n"
            "    submitted = true\n"
            "    errorFlash = false\n"
            "    flow.submit(passwordInput.text)\n",
            "    if (rejectBlockedRequest()) return\n"
            "    var flow = polkitAgent.flow\n"
            "    if (!flow || !flow.isResponseRequired) return\n"
            "    submitted = true\n"
            "    errorFlash = false\n"
            "    flow.submit(passwordInput.text)\n",
        ),
        (
            "  function triggerFailureFeedback() {\n",
            "  function dismissPolkit() {\n"
            "    if (driveDevice !== \"\") {\n"
            "      resetSnapshot()\n"
            "      return\n"
            "    }\n"
            "    resetSnapshot()\n"
            "    closing = true\n"
            "    closeTimer.restart()\n"
            "  }\n\n"
            "  function rejectBlockedRequest() {\n"
            "    return authenticationGate.rejectBlockedRequest()\n"
            "  }\n\n"
            "  AuthenticationGate {\n"
            "    id: authenticationGate\n"
            "    flow: polkitAgent.flow\n"
            "    onRejected: {\n"
            "      root.expected = null\n"
            "      root.dismissPolkit()\n"
            "    }\n"
            "  }\n\n"
            "  function triggerFailureFeedback() {\n",
        ),
        (
            "  Connections {\n"
            "    target: polkitAgent.flow\n",
            "  Connections {\n"
            "    target: polkitAgent.flow\n"
            '    enabled: !root.authenticationBlocked && root.driveDevice === ""\n',
        ),
    ],
    "id: authenticationGate",
)

patch_file(
    "shell/plugins/lock/Service.qml",
    [
        (
            "  function recoverStrandedLock() {\n"
            "    if (!strandedLock || currentlyLocked() || !passwordPamConfigured) return\n\n"
            "    strandedLock = false\n"
            '    logEvent("lock-stranded: recovering")\n'
            "    beginLock()\n"
            "  }\n",
            "  function recoverStrandedLock() {\n"
            "    if (!strandedLock || currentlyLocked() || !passwordPamConfigured) return\n\n"
            '    logEvent("lock-stranded: recovering")\n'
            "    if (beginLock()) strandedLock = false\n"
            "  }\n",
        ),
        (
            "    idleBlankTimer.stop()\n"
            "    sessionLock.locked = false\n"
            '    logEvent("unlocked")\n',
            "    idleBlankTimer.stop()\n"
            "    sessionLock.locked = false\n"
            "    // A successful authentication of our own lock resolves startup uncertainty,\n"
            "    // including discovery that exhausted its retry budget before this lock.\n"
            "    strandedLock = false\n"
            "    strandedLockResolved = true\n"
            '    logEvent("unlocked")\n',
        ),
        (
            "    onExited: function(exitCode) {\n"
            "      // No output to read the lock off yet.\n"
            "      if (exitCode === 2) return\n\n"
            "      root.strandedLockResolved = true\n\n"
            "      // A lock taken while this was in flight is this shell's own.\n"
            "      root.strandedLock = exitCode === 0 && !root.currentlyLocked()\n"
            "      root.recoverStrandedLock()\n"
            "    }\n",
            "    onExited: function(exitCode) {\n"
            "      // An undetermined or failed probe must not open the Polkit gate.\n"
            "      if (exitCode !== 0 && exitCode !== 1) return\n\n"
            "      // Publish the result before resolving discovery so a stranded session\n"
            "      // never looks unlocked to synchronous authentication observers.\n"
            "      root.strandedLock = exitCode === 0 && !root.currentlyLocked()\n"
            "      root.strandedLockResolved = true\n"
            "      root.recoverStrandedLock()\n"
            "    }\n",
        ),
        (
            "  onPasswordPamConfiguredChanged: {\n"
            "    if (!passwordPamConfigured) return\n\n"
            "    strandedLock = false\n"
            "    strandedLockResolved = false\n",
            "  onPasswordPamConfiguredChanged: {\n"
            "    if (!passwordPamConfigured) return\n\n"
            "    strandedLockResolved = false\n"
            "    strandedLock = false\n",
        ),
    ],
    "if (beginLock()) strandedLock = false",
)
