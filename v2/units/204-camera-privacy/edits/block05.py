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


edit('default/hypr/autostart.lua',
     '  hl.exec_cmd("hexciri-hyprland-software-rendering")\n  hl.exec_cmd(o.launch("hexciri-hyprland-monitor-watch"))\n',
     '  hl.exec_cmd("hexciri-hyprland-software-rendering")\n  hl.exec_cmd(\'/usr/bin/python3 -I "$HEXCIRI_PATH/default/hypr/xsettings.py"\')\n  hl.exec_cmd(o.launch("hexciri-hyprland-monitor-watch"))\n',
     'autostart: publish GTK settings to XWayland')

print("xsettings bridge autostart: %d edits applied" % changed)
