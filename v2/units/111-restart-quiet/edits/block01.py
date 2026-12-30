import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-restart-hyprctl"

with open(fp, encoding="utf-8") as f:
    s = f.read()

MARKER = "# Explicit reloads bypass disable_autoreload."
if MARKER in s:
    print("restart-hyprctl pacman lock: already present, skipping")
    sys.exit(0)

old = '# Outside the session (ssh, a remotely started herdr) there is no instance\n# signature, so reach the running Hyprland directly.\nif [[ -n $HYPRLAND_INSTANCE_SIGNATURE ]]; then\n'
new = ('# Explicit reloads bypass disable_autoreload. While a package transaction is\n'
       '# paused and pacman still holds its lock, defer to the transaction\'s resume\n'
       '# hook so partial config updates are not reloaded. If pacman already exited\n'
       '# (e.g. a failed transaction skipped PostTransaction), allow manual reloads.\n'
       'pacman_lock="${OMARCHY_PACMAN_LOCK:-/var/lib/pacman/db.lck}"\n'
       'if [[ -e $pacman_lock ]] && hexciri-hyprland-reload-guard paused; then\n'
       '  exit 0\n'
       'fi\n'
       '\n'
       '# Outside the session (ssh, a remotely started herdr) there is no instance\n'
       '# signature, so reach the running Hyprland directly.\n'
       'if [[ -n $HYPRLAND_INSTANCE_SIGNATURE ]]; then\n')
if s.count(old) != 1:
    sys.exit("ERROR: restart-hyprctl anchor occurs %d times, want 1" % s.count(old))
s = s.replace(old, new, 1)
with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: restart-hyprctl defers to paused package transactions (#24984)")
