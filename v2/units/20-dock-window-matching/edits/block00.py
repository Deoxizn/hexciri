import sys

root = sys.argv[1]
changed = []

# The noAnim helper, verbatim from #20126 (commit 8807715c7). No
# omarchy-named strings in it, so no rename adaptation.
NOANIM_HELPER = """  property var pendingNoAnimUnsets: []

  function scheduleNoAnimUnset(address) {
    if (pendingNoAnimUnsets.indexOf(address) < 0)
      pendingNoAnimUnsets = pendingNoAnimUnsets.concat([address])
    noAnimUnsetTimer.restart()
  }

  function flushNoAnimUnsets() {
    noAnimUnsetTimer.stop()
    var addresses = pendingNoAnimUnsets
    pendingNoAnimUnsets = []
    for (var i = 0; i < addresses.length; i++)
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \\"no_anim\\", value = \\"unset\\", window = \\"address:" + addresses[i] + "\\" })")
  }

  // If the dock is disabled or reloaded within 400ms of restoring a minimized
  // window, flush pending resets immediately so no_anim isn't left stuck on.
  Component.onDestruction: flushNoAnimUnsets()

  Timer {
    id: noAnimUnsetTimer
    interval: 400
    repeat: false
    onTriggered: root.flushNoAnimUnsets()
  }

"""

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # activate(): thread the workspace argument through to bringForward.
    # #20344's map reads window.activated; the pin's windows carry
    # activation on the toplevel, so that half is deliberately NOT ported
    # (see header). The fallback to the focused monitor keeps the
    # single-arg call from DockWindow.qml working unchanged.
    ("shell/plugins/dock/Dock.qml",
     "  function activate(item) {\n"
     "    if (!item) return\n"
     "    var monitor = Hyprland.focusedMonitor\n"
     "    var workspaceId = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1\n"
     "    var mode = root.appLibrary ? root.appLibrary.dockClickMode(item.key) : \"\"\n"
     "    var index = DockModel.pickClickWindow(mode, item.windows.map(function(window) {\n"
     "      return { workspaceId: window.workspaceId, minimized: window.minimized, activated: window.toplevel.activated }\n"
     "    }), workspaceId)\n"
     "    if (index < 0) {\n"
     "      root.launch(item)\n"
     "      return\n"
     "    }\n"
     "    root.bringForward(item.windows[index])\n"
     "  }",
     "  function activate(item, targetWorkspaceId) {\n"
     "    if (!item) return\n"
     "    var workspaceId = Number(targetWorkspaceId)\n"
     "    if (!(workspaceId >= 1)) {\n"
     "      var monitor = Hyprland.focusedMonitor\n"
     "      workspaceId = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1\n"
     "    }\n"
     "    var mode = root.appLibrary ? root.appLibrary.dockClickMode(item.key) : \"\"\n"
     "    var index = DockModel.pickClickWindow(mode, item.windows.map(function(window) {\n"
     "      return { workspaceId: window.workspaceId, minimized: window.minimized, activated: window.toplevel.activated }\n"
     "    }), workspaceId)\n"
     "    if (index < 0) {\n"
     "      root.launch(item)\n"
     "      return\n"
     "    }\n"
     "    root.bringForward(item.windows[index], workspaceId)\n"
     "  }",
     "Dock activate: thread target workspace through to bringForward"),
    # The noAnim helper, inserted after activate() and ahead of
    # bringForward (verbatim #20126). Anchored on activate()'s closing
    # lines rather than the bringForward comment, because the next edit
    # rewrites that comment: anchoring here keeps the re-run "already
    # present" check true after the comment changes.
    ("shell/plugins/dock/Dock.qml",
     "    root.bringForward(item.windows[index], workspaceId)\n"
     "  }\n"
     "\n",
     "    root.bringForward(item.windows[index], workspaceId)\n"
     "  }\n"
     "\n"
     + NOANIM_HELPER,
     "Dock: add noAnim helper (schedule/flushNoAnimUnsets, 400ms timer)"),
    # bringForward: #20126's in-process dispatch rewrite merged with
    # #20344's workspace argument, guards, and tag removal. Address
    # handling stays the pin's (no #19970 validation yet; patch 23).
    ("shell/plugins/dock/Dock.qml",
     "  // A window the dock brings forward lands on top of the others, focused; a\n"
     "  // minimized one first comes back to the workspace in front of the user.\n"
     "  function bringForward(window) {\n"
     "    var address = String(window.address || \"\")\n"
     "    if (!address) {\n"
     "      window.toplevel.activate()\n"
     "      return\n"
     "    }\n"
     "    if (address.indexOf(\"0x\") !== 0) address = \"0x\" + address\n"
     "    var target = \"window = \\\"address:\" + address + \"\\\"\"\n"
     "    var steps = []\n"
     "    var after = []\n"
     "    if (window.minimized) {\n"
     "      var monitor = Hyprland.focusedMonitor\n"
     "      var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1\n"
     "      if (!(workspace >= 1)) return\n"
     "      // A restored window is simply there again, without animating in.\n"
     "      steps.push(\"hl.dsp.window.set_prop({ prop = \\\"no_anim\\\", value = \\\"1\\\", \" + target + \" })\")\n"
     "      steps.push(\"hl.dsp.window.move({ workspace = \\\"\" + workspace + \"\\\", \" + target + \" })\")\n"
     "      after.push(\"hl.dsp.window.set_prop({ prop = \\\"no_anim\\\", value = \\\"unset\\\", \" + target + \" })\")\n"
     "    }\n"
     "    steps.push(\"hl.dsp.focus({ \" + target + \" })\")\n"
     "    steps.push(\"hl.dsp.window.alter_zorder({ mode = \\\"top\\\", \" + target + \" })\")\n"
     "    var dispatch = function(step) { return \"hyprctl dispatch \" + Util.shellQuote(step) }\n"
     "    var command = steps.map(dispatch).join(\" && \")\n"
     "    if (after.length > 0) command += \"; sleep 0.4; \" + after.map(dispatch).join(\"; \")\n"
     "    Util.execDetached(command)\n"
     "  }",
     "  // A window the dock brings forward lands on top of the others, focused; a\n"
     "  // minimized one first comes back to the clicked dock's workspace.\n"
     "  function bringForward(window) {\n"
     "    if (!window) return\n"
     "    var address = String(window.address || \"\")\n"
     "    if (!address) {\n"
     "      if (window.toplevel && typeof window.toplevel.activate === \"function\") window.toplevel.activate()\n"
     "      return\n"
     "    }\n"
     "    if (address.indexOf(\"0x\") !== 0) address = \"0x\" + address\n"
     "    var target = \"window = \\\"address:\" + address + \"\\\"\"\n"
     "    if (window.minimized) {\n"
     "      var workspace = arguments.length > 1 ? Number(arguments[1]) : -1\n"
     "      if (!(workspace >= 1)) {\n"
     "        var monitor = Hyprland.focusedMonitor\n"
     "        workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1\n"
     "      }\n"
     "      if (!(workspace >= 1)) return\n"
     "      // A restored window is simply there again, without animating in.\n"
     "      Hyprland.dispatch(\"hl.dsp.window.set_prop({ prop = \\\"no_anim\\\", value = \\\"1\\\", \" + target + \" })\")\n"
     "      var tags = window.tags || []\n"
     "      for (var i = 0; i < tags.length; i++) {\n"
     "        var tag = String(tags[i] || \"\")\n"
     "        if (/^hexciri-minimized-from-[0-9]+$/.test(tag))\n"
     "          Hyprland.dispatch(\"hl.dsp.window.tag({ tag = \\\"-\" + tag + \"\\\", \" + target + \" })\")\n"
     "      }\n"
     "      Hyprland.dispatch(\"hl.dsp.window.move({ workspace = \\\"\" + workspace + \"\\\", \" + target + \" })\")\n"
     "      scheduleNoAnimUnset(address)\n"
     "    }\n"
     "    Hyprland.dispatch(\"hl.dsp.focus({ \" + target + \" })\")\n"
     "    Hyprland.dispatch(\"hl.dsp.window.alter_zorder({ mode = \\\"top\\\", \" + target + \" })\")\n"
     "  }",
     "Dock bringForward: in-process dispatch + workspace arg + guards + tag removal"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("dock-window-matching patch: %d file edits applied" % len(changed))
