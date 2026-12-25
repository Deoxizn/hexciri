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


# Drop dead progressText from media/Service.qml (PR #24350).
edit("shell/plugins/services/media/Service.qml",
     '''      value: String(step.percent),
      progressText: I18n.formatNumber(step.percent) + "%",
      max: "100",''',
     '''      value: String(step.percent),
      max: "100",''',
     "media/Service.qml drops dead progressText")

# BrightnessKeys.qml: drop progressText and the now-unused Commons import.
edit("shell/services/BrightnessKeys.qml",
     "import Quickshell.Io\nimport qs.Commons\nimport \"BrightnessModel.js\" as BrightnessModel\n",
     "import Quickshell.Io\nimport \"BrightnessModel.js\" as BrightnessModel\n",
     "BrightnessKeys.qml drops unused Commons import")

edit("shell/services/BrightnessKeys.qml",
     '''      value: String(percent),
      progressText: I18n.formatNumber(percent) + "%",
      max: "100",''',
     '''      value: String(percent),
      max: "100",''',
     "BrightnessKeys.qml drops dead progressText")

# OsdModel.js: drop rawProgressText param; derive the label from the
# already-clamped percent.
edit("shell/plugins/osd/OsdModel.js",
     "function stateForShow(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration, fmt) {",
     "function stateForShow(iconName, rawMessage, rawValue, rawMax, rawDuration, fmt) {",
     "OsdModel.js stateForShow drops rawProgressText param")

edit("shell/plugins/osd/OsdModel.js",
     '    message: String(rawMessage || (hasProgress ? (rawProgressText || number(percent) + "%") : "")),',
     '    message: String(rawMessage || (hasProgress ? (number(percent) + "%") : "")),',
     "OsdModel.js derives label from clamped percent")

# Osd.qml: drop rawProgressText from show() and open().
edit("shell/plugins/osd/Osd.qml",
     "  function show(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration) {\n    var next = OsdModel.stateForShow(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration, Commons.I18n.formatNumber)",
     "  function show(iconName, rawMessage, rawValue, rawMax, rawDuration) {\n    var next = OsdModel.stateForShow(iconName, rawMessage, rawValue, rawMax, rawDuration, Commons.I18n.formatNumber)",
     "Osd.qml show() drops rawProgressText")

edit("shell/plugins/osd/Osd.qml",
     '      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.progressText || "", p.duration === undefined ? "1200" : String(p.duration))',
     '      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.duration === undefined ? "1200" : String(p.duration))',
     "Osd.qml open() drops progressText")

print("osd-progress-clamp: %d edits applied" % changed)