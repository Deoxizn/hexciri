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
    print("patched: %s" % label)


# Upstream #23362: manual brightness can be turned all the way down, and a
# blank IPC value must not black the display.
edit("shell/plugins/panels/monitor/Model.js",
     """function clampBrightness(value) {
  var n = Number(value)
  if (!isFinite(n)) return 1
  return Math.max(1, Math.min(100, Math.round(n)))
}
""",
     """function clampBrightness(value) {
  var n = Number(value)
  if (!isFinite(n) || value == null || String(value).trim() === "") return 1
  return Math.max(0, Math.min(100, Math.round(n)))
}
""",
     "monitor model accepts zero brightness")

edit("shell/plugins/panels/monitor/Panel.qml",
     """  function brightnessIpc(percent) {
    var value = Number(percent)
    root.setBrightness(value)
    return "got " + root.pendingBrightnessPercent
  }
""",
     """  function brightnessIpc(percent) {
    root.setBrightness(percent)
    return "got " + root.pendingBrightnessPercent
  }
""",
     "monitor IPC keeps the raw value for the clamp")

edit("shell/plugins/panels/monitor/Panel.qml",
     """                minimum: 1
                maximum: 100
                step: 1
                value: Math.max(1, root.currentBrightness)
""",
     """                minimum: 0
                maximum: 100
                step: 1
                value: Math.max(0, root.currentBrightness)
""",
     "brightness slider reaches zero")

print("monitor brightness zero: %d edits applied" % changed)
