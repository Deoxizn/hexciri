import sys

root = sys.argv[1]
fp = root + "/default/hypr/bindings/tiling.lua"

# Upstream #23163: Super+Alt+M brings the last minimized window back.
OLD = 'o.bind("SUPER + M", "Minimize window to the dock", "hexciri-hyprland-window-minimize")\n'
NEW = OLD + 'o.bind("SUPER + ALT + M", "Restore last minimized window", "hexciri-hyprland-window-restore")\n'

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("restore bind: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): restore bind" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: Super+Alt+M restores the last minimized window")
print("restore bind: done")
