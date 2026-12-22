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


edit('shell/services/BrightnessKeys.qml',
     '      if (!deviceProc.running) deviceProc.running = true\n      return false\n    }\n    var current = Math.round(100 * level / max)\n\n    setProc.command = ["brightnessctl", "-q", "-d", device, "set", BrightnessModel.brightnessKeyTarget(action, current) + "%"]\n    setProc.running = true\n    return true\n  }\n',
     '      if (!deviceProc.running) deviceProc.running = true\n      return false\n    }\n    setProc.command = ["brightnessctl", "-q", "-d", device, "set", BrightnessModel.brightnessKeyTarget(action, level, max)]\n    setProc.running = true\n    return true\n  }\n',
     'shell/services/BrightnessKeys.qml hunk 1')

print("group D 28-theme-switcher-perf: %d edits applied" % changed)
