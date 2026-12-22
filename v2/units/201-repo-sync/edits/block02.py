import sys

root = sys.argv[1]
fp = root + "/shell/plugins/menu/MenuModel.js"

# Pointer Speed's checked commands are guard readers too (upstream #23653).
# It lives here because this is the last unit that edits MenuModel.js.
OLD = '  "hexciri-hyprland-corners",\n'
NEW = '  "hexciri-hyprland-corners",\n  "hexciri-hyprland-pointer-speed",\n'

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("pointer speed guard reader: already present, skipping")
elif s.count(OLD) != 1:
    print("ERROR: anchor not found exactly once in %s (count %d)" % (fp, s.count(OLD)), file=sys.stderr)
    sys.exit(1)
else:
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: pointer speed is a guard reader")
