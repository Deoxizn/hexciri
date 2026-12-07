import sys
fork = sys.argv[1]
def read(p):
    with open(p) as f:
        return f.read()
def write(p, t):
    with open(p, "w") as f:
        f.write(t)
def must_replace(path, old, new, what, marker=None):
    t = read(path)
    if (marker if marker is not None else new) in t:
        print("  update: " + what + " (already applied, skipping)")
        return
    assert old in t, what + ": pattern not found in " + path
    assert t.count(old) == 1, what + ": pattern not unique in " + path
    write(path, t.replace(old, new, 1))
    print("  update: " + what)
_p = fork + "/bin/hexciri-update-restart"
must_replace(_p,
    '  hexciri-shell hexciri.system-update refresh >/dev/null 2>&1 || true\nfi',
    '  hexciri-shell hexciri.system-update refresh >/dev/null 2>&1 || true\n\n  # Hexciri: GlobalShortcuts must be registered AFTER the last Hyprland\n  # reload (2026-11-24, Devi: shell restarted before the reload, reload\n  # dropped omarchy:menu.root / omarchy:ipc.hexciri.dock.apps, update\n  # ended with Super+Space / Super+Alt+Space dead). Poll, restart the\n  # shell once more if either is missing, poll again. Best-effort.\n  if pgrep -x Hyprland >/dev/null 2>&1 && command -v hyprctl >/dev/null 2>&1; then\n    _gs_ok=0\n    for _gs_try in 1 2 3 4 5 6 7 8 9 10; do\n      if hyprctl globalshortcuts 2>/dev/null | grep -q \'omarchy:menu.root\' && hyprctl globalshortcuts 2>/dev/null | grep -q \'omarchy:ipc.hexciri.dock.apps\'; then _gs_ok=1; break; fi\n      sleep 0.5\n    done\n    if [[ $_gs_ok == "0" ]]; then\n      hexciri-restart-shell || true\n      for _gs_try in 1 2 3 4 5 6 7 8 9 10; do\n        if hyprctl globalshortcuts 2>/dev/null | grep -q \'omarchy:menu.root\' && hyprctl globalshortcuts 2>/dev/null | grep -q \'omarchy:ipc.hexciri.dock.apps\'; then _gs_ok=1; break; fi\n        sleep 0.5\n      done\n    fi\n    if [[ $_gs_ok == "1" ]]; then echo "GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu"; else echo "GlobalShortcuts still missing after shell restart (omarchy:menu.root / omarchy:ipc.hexciri.dock.apps; run: hexciri-restart-shell)"; fi\n    unset _gs_ok _gs_try\n  fi\nfi',
    "restart re-registers GlobalShortcuts after the last Hyprland reload")
