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


edit('shell/Ui/OverlayWindow.qml',
     '    return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null\n  }\n',
     '    return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null\n  }\n\n  // Whether a showing overlay sits on another output than the focused one.\n  // Until it reveals, the compositor has just placed it on the focused output\n  // and Qt may still report the previous screen.\n  function awayFromFocus() {\n    var focused = Hyprland.focusedMonitor\n    return shown && !remapping && hasRevealed && !!targetMonitor && !!focused\n      && targetMonitor.name !== focused.name\n  }\n\n  // Move a showing overlay to the focused output, as a fresh open would, for\n  // content that is about that output (an OSD for the monitor just adjusted).\n  // The compositor still places the new surface.\n  function followFocus() {\n    if (awayFromFocus()) remap()\n  }\n',
     'shell/Ui/OverlayWindow.qml hunk 1')

edit('shell/plugins/osd/Osd.qml',
     '    duration = next.duration\n    opened = true\n',
     '    duration = next.duration\n    // An update while open is about the focused output: a brightness key\n    // pressed on another monitor moves the OSD there, as a fresh one opens.\n    if (opened) panel.followFocus()\n    opened = true\n',
     'shell/plugins/osd/Osd.qml hunk 2')

print("OSD follows focus: %d edits applied" % changed)
