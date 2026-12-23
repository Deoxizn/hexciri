import sys

root = sys.argv[1]
fp = root + "/default/hypr/bindings/utilities.lua"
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


edit('end)\n\no.bind("SUPER + CTRL + L", "Lock system", "hexciri-system-lock")\n',
     'end)\n\no.bind("SUPER + CTRL + L", "Lock system", "hexciri-system-lock")\n-- KEY_SCREENLOCK (evdev 152) collides with XF86Screensaver in case-insensitive keysym lookup.\no.bind("code:160", "Lock system", "hexciri-system-lock")\n',
     'screenlock bind hunk 1')

print("screenlock bind: %d edits applied" % changed)
