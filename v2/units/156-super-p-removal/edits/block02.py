import sys

root = sys.argv[1]
fp = root + "/default/hypr/bindings/tiling.lua"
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


edit('''-- Going backwards lowers the window it leaves instead of raising the one it lands on: bring_to_top
-- moves the active window to the end of the same list cycle_next walks, so a raise here ping-pongs.
o.bind("ALT + SHIFT + TAB", "Reveal active window on top", hl.dsp.window.alter_zorder({ mode = "bottom" }))
o.bind("ALT + TAB", "Focus on next window", hl.dsp.window.cycle_next())
o.bind("ALT + SHIFT + TAB", "Focus on previous window", hl.dsp.window.cycle_next({ next = false }))
o.bind("ALT + TAB", "Reveal active window on top", hl.dsp.window.bring_to_top())
''',
     '''-- Going backwards lowers the window it leaves instead of raising the one it lands on: bring_to_top
-- moves the active window to the end of the same list cycle_next walks, so a raise here ping-pongs.
-- Going forwards, the raise lives in hexciri-hyprland-window-cycle after its cycle dispatch: as a
-- separate bind it would run before the external command cycles focus and raise the window being
-- left. Going backwards, alter_zorder runs as a bind before the command spawns, which is the
-- order it needs.
-- Monocle windows all cover the workspace, so the generic window cycle cannot reach them; the
-- cycle command dispatches the layout cycle there instead (see hexciri-hyprland-window-cycle).
o.bind("ALT + SHIFT + TAB", "Reveal active window on top", hl.dsp.window.alter_zorder({ mode = "bottom" }))
o.bind("ALT + TAB", "Focus on next window", "hexciri-hyprland-window-cycle")
o.bind("ALT + SHIFT + TAB", "Focus on previous window", "hexciri-hyprland-window-cycle back")
''',
     'tiling.lua: choose layout cycle on monocle workspaces')

print("monocle window cycle binds: %d edits applied" % changed)
