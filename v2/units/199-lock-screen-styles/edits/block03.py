import sys

root = sys.argv[1]
fp = root + "/shell/plugins/lock/Service.qml"

# Upstream #23541, lock half, reworked: this fork has no syncSessionLocked /
# publishSessionLocked path, but it does have currentlyLocked(). Hyprland's
# workspace reconcile keeps focus off a monitor that comes back while locked,
# and its Lua cannot ask, so publish each lock change over hyprctl.
OLD = """  function currentlyLocked() {
    return lockRequested || sessionLock.locked || sessionLock.secure
  }
"""
NEW = OLD + """
  // Serialized so a delayed lock update cannot undo an unlock.
  property var compositorLockPublished: null

  function publishCompositorLock() {
    var value = currentlyLocked()
    if (compositorLockProcess.running || value === compositorLockPublished) return
    compositorLockProcess.targetLocked = value
    compositorLockProcess.command = ["hyprctl", "eval",
      "if o.workspaces and o.workspaces.set_session_locked then o.workspaces.set_session_locked(" + (value ? "true" : "false") + ") end"]
    compositorLockProcess.running = true
  }

  Process {
    id: compositorLockProcess
    property bool targetLocked: false
    onExited: function(exitCode) {
      root.compositorLockPublished = exitCode === 0 ? targetLocked : null
      if (exitCode === 0 || targetLocked !== root.currentlyLocked())
        Qt.callLater(root.publishCompositorLock)
    }
  }

  onLockedChanged: publishCompositorLock()
  onStrandedLockChanged: publishCompositorLock()
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("lock focus publish: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): lock publish" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: lock publishes its focus hint to Hyprland")
print("lock focus publish: done")
