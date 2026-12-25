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
    if old not in s:
        print("WARN: anchor not found in %s (%s), skipping" % (fp, label))
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Port of upstream PR #24333: ensure 1.5x scale preset is present
# (Hyprland auto-scale targets 1x/1.5x/2x). Keep Hexciri's 1.33 and 1.6.
scaling = root + "/bin/hexciri-hyprland-monitor-scaling"
try:
    with open(scaling) as f:
        s = f.read()
    if "1.5" not in s.split("SCALES=")[1].split("\n")[0]:
        s = s.replace("SCALES=(1 1.25 1.33 1.6 2 3 4)", "SCALES=(1 1.25 1.33 1.5 1.6 2 3 4)", 1)
        with open(scaling, "w") as f:
            f.write(s)
        changed += 1
        print("patched: monitor-scaling SCALES adds 1.5x")
    else:
        print("monitor-scaling SCALES: 1.5x already present, skipping")
except FileNotFoundError:
    print("WARN: monitor-scaling not in fork output, skipping", file=sys.stderr)

# Panel.qml scalePresets
panel = root + "/shell/plugins/panels/monitor/Panel.qml"
try:
    with open(panel) as f:
        ps = f.read()
    old = 'readonly property var scalePresets: ["1", "1.25", "1.33", "1.6", "2", "3", "4"]'
    new = 'readonly property var scalePresets: ["1", "1.25", "1.33", "1.5", "1.6", "2", "3", "4"]'
    if new in ps:
        print("monitor Panel.qml scalePresets: 1.5x already present, skipping")
    elif old in ps:
        ps = ps.replace(old, new, 1)
        with open(panel, "w") as f:
            f.write(ps)
        changed += 1
        print("patched: monitor Panel.qml scalePresets adds 1.5x")
    else:
        print("WARN: monitor Panel.qml scalePresets anchor not found", file=sys.stderr)
except FileNotFoundError:
    print("WARN: monitor Panel.qml not in fork output, skipping", file=sys.stderr)

print("scale-1.5-preset: %d edits applied" % changed)