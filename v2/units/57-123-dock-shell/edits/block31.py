import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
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


# Upstream #23580: the workspace can report no fullscreen window while a
# toplevel still carries a stale fullscreen flag.
edit("shell/plugins/dock/DockModel.js",
     """function pickClickWindow(mode, windows, workspaceId) {
""",
     """// When the workspace itself reports no fullscreen window, ignore any stale
// toplevel still carrying an old fullscreen flag.
function fullscreenMode(toplevels, workspaceId, hasFullscreen) {
  if (!hasFullscreen) return 0
  var mode = 0
  var list = toplevels || []
  for (var i = 0; i < list.length; i++) {
    var toplevel = list[i]
    if (!toplevel || !toplevel.workspace || toplevel.workspace.id !== workspaceId) continue
    var ipc = toplevel.lastIpcObject
    mode = Math.max(mode, ipc && ipc.fullscreen ? ipc.fullscreen : 0)
  }
  return mode
}

function pickClickWindow(mode, windows, workspaceId) {
""",
     "DockModel knows the stale-fullscreen rule")

edit("shell/plugins/dock/DockModel.js",
     "    pickClickWindow: pickClickWindow\n",
     "    pickClickWindow: pickClickWindow,\n    fullscreenMode: fullscreenMode\n",
     "DockModel exports it")

edit("shell/plugins/dock/DockWindow.qml",
     """  function currentFullscreenMode() {
    var mode = 0
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      if (!toplevel.workspace || toplevel.workspace.id !== workspaceId) continue
      var ipc = toplevel.lastIpcObject
      mode = Math.max(mode, ipc && ipc.fullscreen ? ipc.fullscreen : 0)
    }
    return mode
  }
""",
     """  function currentFullscreenMode() {
    return DockModel.fullscreenMode(Hyprland.toplevels.values, workspaceId, !!workspace && workspace.hasFullscreen)
  }
""",
     "DockWindow uses the workspace's fullscreen state")

print("stale fullscreen toplevels: %d edits applied" % changed)
