import sys

root = sys.argv[1]
fp = root + "/shell/plugins/dock/Dock.qml"

# Upstream #23360: raising a tiled window also changes the order cycle_next
# walks. Only a floating window is raised.
OLD_COMMENT = """  // A window the dock brings forward lands on top of the others, focused; a
  // minimized one first comes back to the workspace in front of the user.
"""
NEW_COMMENT = """  // A minimized window first comes back to the workspace in front of the user.
"""
OLD = """    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \\"top\\", " + target + " })")
"""
NEW = """    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    // Raising a tiled window also changes the order cycle_next walks.
    Hyprland.dispatch(`function()
      local window = hl.get_window("address:${address}")
      if window and window.floating then
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = window }))
      end
    end`)
"""

with open(fp) as f:
    s = f.read()
changed = 0
for old, new, label in ((OLD_COMMENT, NEW_COMMENT, "bringForward comment"),
                       (OLD, NEW, "raise only floating windows")):
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)
with open(fp, "w") as f:
    f.write(s)
print("dock cycle order: %d edits applied" % changed)
