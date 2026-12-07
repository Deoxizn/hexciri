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
    '    hexciri-restart-hyprctl && echo "Hyprland config reloaded (hyprctl reload)"\n  fi\nfi',
    '    hexciri-restart-hyprctl && echo "Hyprland config reloaded (hyprctl reload)"\n  fi\n\n  # Hexciri: tell the stock system-update widget to recheck now\n  # (2026-11-24, Devi: its icon stayed on after an update because it\n  # only rechecks every 6h / on network-online and nothing ever told\n  # it to refresh. Its own ShellIpc refresh, same pattern as\n  # `hexciri-shell hexciri.dock refresh`. Best-effort: the widget may\n  # not be in the active bar (Nyxiri bar uses arch-updates).)\n  hexciri-shell hexciri.system-update refresh >/dev/null 2>&1 || true\nfi',
    "restart refreshes the system-update widget after an update",
    marker="# Hexciri: tell the stock system-update widget to recheck now")
