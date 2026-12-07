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
    "  hexciri-restart-shell || true\nfi",
    "  hexciri-restart-shell || true\n"
    "\n"
    "  # Hexciri: reload Hyprland config after the shell restart (2026-11-24,\n"
    "  # Devi: emergency mode kept coming back after every update because\n"
    "  # nothing reloaded Hyprland after the installer replaced\n"
    "  # default/hypr/*.lua; this step only restarted Quickshell, and\n"
    "  # theme-set reloads Hyprland only on a real theme change. Reload\n"
    "  # here too, so EVERY update reloads it, even when the installer\n"
    "  # does not re-run. Best-effort, never fails the update; no-op\n"
    "  # when Hyprland is not running (tty3).\n"
    "  if pgrep -x Hyprland >/dev/null 2>&1 && command -v hexciri-restart-hyprctl >/dev/null 2>&1; then\n"
    "    hexciri-restart-hyprctl && echo \"Hyprland config reloaded (hyprctl reload)\"\n"
    "  fi\nfi",
    "restart reloads Hyprland config after the shell restart",
    marker="# Hexciri: reload Hyprland config after the shell restart")
