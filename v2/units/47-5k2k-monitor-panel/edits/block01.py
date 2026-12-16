import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


# Upstream #23355: offer 1.33x, the common 1080p/1440p preset, beside the others.
edit("bin/hexciri-hyprland-monitor-scaling",
     "SCALES=(1 1.25 1.6 2 3 4)\n",
     "SCALES=(1 1.25 1.33 1.6 2 3 4)\n",
     "scaling: 1.33 is a preset")

edit("bin/hexciri-hyprland-monitor-scaling",
     "1 | 1.25 | 1.6 | 2 | 3 | 4)\n",
     "1 | 1.25 | 1.33 | 1.6 | 2 | 3 | 4)\n",
     "scaling: 1.33 is accepted as an argument")

edit("shell/plugins/panels/monitor/Panel.qml",
     '  readonly property var scalePresets: ["1", "1.25", "1.6", "2", "3", "4"]\n',
     '  readonly property var scalePresets: ["1", "1.25", "1.33", "1.6", "2", "3", "4"]\n',
     "monitor panel: 1.33 is a preset")

print("1.33 scale preset: %d edits applied" % changed)
