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


# btm is the default Activity TUI; hyprsm replaces it while installed.
edit('default/hypr/bindings/utilities.lua',
     'o.bind("SUPER + SHIFT + T", "Activity", { tui = "btm" })\n',
     '-- Hyprsm replaces btm while installed; removing it switches back on reload.\n'
     'o.bind("SUPER + SHIFT + T", "Activity", { tui = o.cmd_present("hyprsm") and "hyprsm" or "btm" })\n',
     'Activity bind uses hyprsm when installed')

# gnome-calculator is the default calculator; hyprcalc replaces it while installed.
edit('default/hypr/bindings/applications.lua',
     '  o.bind("SUPER + SHIFT + Q", "Calculator", "gnome-calculator")\n'
     '  o.bind("XF86Calculator", "Calculator", "gnome-calculator")\n',
     '  -- Hyprcalc replaces gnome-calculator while installed; removing it switches back on reload.\n'
     '  local calculator = o.cmd_present("hyprcalc") and "hyprcalc" or "gnome-calculator"\n'
     '  o.bind("SUPER + SHIFT + Q", "Calculator", calculator)\n'
     '  o.bind("XF86Calculator", "Calculator", calculator)\n',
     'Calculator binds use hyprcalc when installed')

print("optional package keybind switching: %d edits applied" % changed)
