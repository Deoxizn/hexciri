import os
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("ERROR: %s not in fork output, cannot apply %s" % (path, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old in s:
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s.replace(old, new, 1))
        changed += 1
        print("patched: %s" % label)
        return
    if new in s:
        print("%s: already present, skipping" % label)
        return
    print("ERROR: anchor not found in %s: %s" % (fp, label), file=sys.stderr)
    sys.exit(1)


# --- theme font/icon family in the bar + prose family in notifications (#24990) ---
edit(
    "shell/Ui/BarIconButton.qml",
    "        text: root.text\n"
    "        fontFamily: root.fontFamily\n"
    "        fontSize: root.fontSize\n",
    "        text: root.text\n"
    "        fontFamily: root.iconFontFamily\n"
    "        fontSize: root.fontSize\n",
    "BarIconButton.qml icon font family",
)

edit(
    "shell/Ui/OpticalGlyph.qml",
    "    // flat top of a rounded square steps up at its ends.\n"
    "    renderType: root.paintedSize > 0 ? Text.QtRendering : Text.NativeRendering\n",
    "    // flat top of a rounded square steps up at its ends. One already the right\n"
    "    // size, as a theme may draw them pixel for pixel, is left as it is.\n"
    "    renderType: root.paintedSize > 0 && Math.abs(root.paintedScale - 1) > 0.01 ? Text.QtRendering : Text.NativeRendering\n",
    "OpticalGlyph.qml native render at exact size",
)

edit(
    "shell/Ui/WidgetButton.qml",
    "  property string fontFamily: bar ? bar.fontFamily : Style.font.family\n"
    "  property real fontSize: Style.font.body\n",
    "  property string fontFamily: bar ? bar.fontFamily : Style.font.family\n"
    "  // A widget that names its own font keeps it.\n"
    "  readonly property string iconFontFamily: Style.bar.iconFamily && bar && fontFamily === bar.fontFamily ? Style.bar.iconFamily : fontFamily\n"
    "  property real fontSize: Style.font.body\n",
    "WidgetButton.qml iconFontFamily",
)
edit(
    "shell/Ui/WidgetButton.qml",
    "      OpticalGlyph {\n"
    "        text: root.text\n"
    "        fontFamily: root.fontFamily\n"
    "        fontSize: root.fontSize\n",
    "      OpticalGlyph {\n"
    "        text: root.text\n"
    "        fontFamily: root.iconFontFamily\n"
    "        fontSize: root.fontSize\n",
    "WidgetButton.qml icon glyph font",
)

print("theme fonts/UI prose consumers: %d edits applied" % changed)
