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
    '  hexciri-shell hexciri.system-update refresh >/dev/null 2>&1 || true\n\n  # Hexciri: GlobalShortcuts must be registered AFTER the last Hyprland\n  # reload (2026-11-24, Devi: shell restarted before the reload, reload\n  # dropped omarchy:menu.root / omarchy:ipc.hexciri.dock.apps, update\n  # ended with Super+Space / Super+Alt+Space dead). Poll, restart the\n  # shell once more if either is missing, poll again. Best-effort.\n  # 2026-12-09: the 5s poll was too short for the reload/re-register\n  # race (a 21:00 update restarted the shell twice: the fallback fired\n  # while registration was still in flight). Poll up to 20s, one\n  # hyprctl snapshot per check so both names come from the same\n  # listing, and log when the fallback fires.\n  if pgrep -x Hyprland >/dev/null 2>&1 && command -v hyprctl >/dev/null 2>&1; then\n    _gs_wait() {\n      local _gs_end=$((SECONDS + ${1:-20})) _gs_out=""\n      while [[ $SECONDS -lt $_gs_end ]]; do\n        _gs_out="$(hyprctl globalshortcuts 2>/dev/null || true)"\n        if printf \'%s\' "$_gs_out" | grep -q \'omarchy:menu.root\' && printf \'%s\' "$_gs_out" | grep -q \'omarchy:ipc.hexciri.dock.apps\'; then return 0; fi\n        sleep 0.5\n      done\n      return 1\n    }\n    if _gs_wait 20; then\n      _gs_ok=1\n    else\n      _gs_ok=0\n      echo "GlobalShortcuts not registered after 20s, restarting shell once more (fallback)"\n      mkdir -p "$HOME/.local/state/hexciri" 2>/dev/null || true\n      echo "$(date \'+%Y-%m-%d %H:%M:%S\') hexciri-update-restart: GlobalShortcuts fallback fired after 20s without both shortcuts, restarting shell" >>"$HOME/.local/state/hexciri/globalshortcuts-fallback.log" 2>/dev/null || true\n      hexciri-restart-shell || true\n      if _gs_wait 20; then _gs_ok=1; else _gs_ok=0; fi\n    fi\n    if [[ $_gs_ok == "1" ]]; then echo "GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu"; else echo "GlobalShortcuts still missing after shell restart (omarchy:menu.root / omarchy:ipc.hexciri.dock.apps; run: hexciri-restart-shell)"; fi\n    unset _gs_ok _gs_wait\n  fi\nfi',
    "restart re-registers GlobalShortcuts after the last Hyprland reload",
    marker='    _gs_wait() {\n      local _gs_end=$((SECONDS + ${1:-20})) _gs_out=""')
