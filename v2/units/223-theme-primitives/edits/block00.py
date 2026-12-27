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


# Add cornerRoundingPower property to Style.qml (compat: defaults to 2).
edit("shell/Commons/Style.qml",
     "  property int cornerRadius: 0\n  property int gapsOut: 5\n",
     "  property int cornerRadius: 0\n  property int gapsOut: 5\n\n  // Corner rounding power (squircle exponent). Legacy themes default to 2.\n  property real cornerRoundingPower: 2\n",
     "Style.qml adds cornerRoundingPower")

print("theme-primitives: %d edits applied" % changed)
