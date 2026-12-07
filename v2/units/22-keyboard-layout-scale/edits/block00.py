import sys

root = sys.argv[1]
changed = []

# The PR's hunk, verbatim: a Translate transform on the WidgetButton that
# reads the hosting monitor's scale and drops the 1.5px offset at 1.25x.
# Ported exactly as upstream wrote it, including the comment and the
# absence of blank lines around the block (the .diff hunk is +261,15:
# 6 context lines + 9 added lines, no added blanks).
TRANSFORM = """    // Align the painted language label with the neighboring bar icons.
    transform: Translate {
      y: {
        const window = root.QsWindow.window
        const monitor = window && window.screen ? Hyprland.monitorFor(window.screen) : null
        const scale = monitor && monitor.lastIpcObject ? monitor.lastIpcObject.scale : 1
        return scale === 1.25 ? 0 : 1.5
      }
    }
"""

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # KeyboardLayout.qml: the scale-aware Translate on the label button,
    # inserted between fontSize and horizontalMargin (PR #20356).
    ("shell/plugins/bar/widgets/KeyboardLayout.qml",
     "    fontSize: Style.font.caption\n"
     "    horizontalMargin: 6",
     "    fontSize: Style.font.caption\n"
     + TRANSFORM +
     "    horizontalMargin: 6",
     "KeyboardLayout label button: scale-aware Translate (PR #20356)"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("keyboard-layout-scale patch: %d file edits applied" % len(changed))
