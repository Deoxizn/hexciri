import sys

root = sys.argv[1]
fp = root + "/default/hypr/apps/hexciri.lua"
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


# Hyprcalc opens windowed (floating, centered) by default, like GNOME
# Calculator, instead of tiling full screen. Its own mode resizes still apply.
edit('o.window({ class = "^(org\\\\.gnome\\\\.Calculator|gnome-calculator)$" }, { float = true, center = true })\n',
     'o.window({ class = "^(org\\\\.gnome\\\\.Calculator|gnome-calculator)$" }, { float = true, center = true })\n'
     '\n'
     '-- Hyprcalc (optional [hexciri] package): windowed by default, floating and\n'
     '-- centered like GNOME Calculator; its own layout sets the size per mode.\n'
     'o.window({ class = "^(hyprcalc)$" }, { float = true, center = true })\n',
     'hyprcalc windowed by default')

print("hyprcalc windowed rule: %d edits applied" % changed)
