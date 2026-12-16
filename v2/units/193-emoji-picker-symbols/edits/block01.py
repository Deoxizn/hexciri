import sys

root = sys.argv[1]
fp = root + "/shell/plugins/emojis/Emojis.qml"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Upstream #23412: remember which window had focus when the picker opened, so
# inserting the emoji goes back there instead of wherever the pointer left it.
edit("""import Quickshell
import Quickshell.Io
""",
     """import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
""",
     "emoji picker imports Hyprland")

edit("""  property bool opened: false
""",
     """  property bool opened: false
  property string targetWindowAddress: ""
""",
     "emoji picker remembers the target window")

edit("""  function open(payloadJson) {
    root.opened = true
""",
     """  function currentTargetWindowAddress() {
    var active = Hyprland.activeToplevel
    if (!active || !active.workspace) return ""
    var monitor = Hyprland.focusedMonitor
    var special = monitor && monitor.lastIpcObject ? monitor.lastIpcObject.specialWorkspace : null
    var specialName = special && special.name ? String(special.name) : ""
    var onFocusedWorkspace = active.workspace === Hyprland.focusedWorkspace
      || (!!specialName && active.workspace.name === specialName)
    if (!onFocusedWorkspace) return ""
    var address = String(active.address || "").trim()
    if (address && address.indexOf("0x") !== 0) address = "0x" + address
    return /^0x[0-9a-f]+$/i.test(address) ? address : ""
  }

  function open(payloadJson) {
    root.targetWindowAddress = root.currentTargetWindowAddress()
    root.opened = true
""",
     "emoji picker records focus on open")

edit("""  function applySelected(emoji) {
    if (!emoji) return
    root.dismiss()
    Quickshell.execDetached([root.omarchyPath + "/bin/hexciri-menu-emoji-insert", emoji])
  }
""",
     """  function applySelected(emoji) {
    if (!emoji) return
    var targetWindow = root.targetWindowAddress
    root.dismiss()
    var cmd = [root.omarchyPath + "/bin/hexciri-menu-emoji-insert", emoji]
    if (targetWindow) cmd.push(targetWindow)
    Quickshell.execDetached(cmd)
  }
""",
     "emoji picker passes the target window")

print("emoji origin restore: %d edits applied" % changed)
