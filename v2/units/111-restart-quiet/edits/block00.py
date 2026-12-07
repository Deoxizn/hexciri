import sys

root = sys.argv[1]
rel = "bin/hexciri-update-restart"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(root + "/" + rel, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot quiet the restart lines" % rel)


def _edit(anchor, new, what):
    global s
    if new in s:
        print("%s already present, skipping" % what)
        return 0
    if s.count(anchor) != 1:
        _die('%s anchor occurs %d times, want exactly 1' % (what, s.count(anchor)))
    s = s.replace(anchor, new, 1)
    if s.count(new) != 1:
        _die('%s occurs %d times after the edit, want exactly 1' % (what, s.count(new)))
    print("patched: %s" % what)
    return 1


# Edit 1 (patch 08 section 8d): the Hyprland reload line. The reload
# itself is unchanged; only the echo is gated on verbose. The string
# stays in the file so install.sh's placement verification keeps passing.
edits = 0
edits += _edit(
    '    hexciri-restart-hyprctl && echo "Hyprland config reloaded (hyprctl reload)"\n',
    '    hexciri-restart-hyprctl && [[ ${HEXCIRI_VERBOSE:-0} == "1" ]] && echo "Hyprland config reloaded (hyprctl reload)"\n',
    "hyprctl reload line",
)

# Edit 2 (patch 08 section 8f): the GlobalShortcuts success line. Only
# the success echo is gated; the failure echo ("GlobalShortcuts still
# missing ...") stays unconditional, it is a real problem. The string
# stays in the file so install.sh's placement verification keeps passing.
edits += _edit(
    '    if [[ $_gs_ok == "1" ]]; then echo "GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu"; else echo "GlobalShortcuts still missing after shell restart (omarchy:menu.root / omarchy:ipc.hexciri.dock.apps; run: hexciri-restart-shell)"; fi\n',
    '    if [[ $_gs_ok == "1" ]]; then [[ ${HEXCIRI_VERBOSE:-0} == "1" ]] && echo "GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu"; else echo "GlobalShortcuts still missing after shell restart (omarchy:menu.root / omarchy:ipc.hexciri.dock.apps; run: hexciri-restart-shell)"; fi\n',
    "GlobalShortcuts registered line",
)

with open(root + "/" + rel, "w", encoding="utf-8") as f:
    f.write(s)
