import sys
fork = sys.argv[1]
path = fork + "/default/hypr/apps/hexciri.lua"
MARKER = "org\\\\.gnome\\\\.Calculator|gnome-calculator"  # literal file text: Lua source escapes the dots (\\.)
ANCHOR = (
    "-- Image viewer: opaque, always: 1.0 override, Devi 2026-11-11.\n"
    "o.window({ class = \"^(imv)$\" }, { opacity = \"1.0 override 1.0 override\" })\n"
)
RULE = (
    "\n"
    "-- Calculator (Super+Shift+C, gnome-calculator): float, centered. A\n"
    "-- calculator is a popup tool, not a tile. Devi 2026-11-27. Class is the\n"
    "-- Wayland app-id org.gnome.Calculator (gnome-calculator accepted too).\n"
    "o.window({ class = \"^(org\\\\.gnome\\\\.Calculator|gnome-calculator)$\" }, { float = true, center = true })\n"
)
try:
    with open(path) as f:
        text = f.read()
except FileNotFoundError:
    print("ERROR: %s not found in fork output, patch 08 must be applied first" % path, file=sys.stderr)
    sys.exit(1)
if MARKER in text:
    print("default/hypr/apps/hexciri.lua: already present, skipping")
    sys.exit(0)
assert text.count(ANCHOR) == 1, "calculator anchor not unique in %s (count %d)" % (path, text.count(ANCHOR))
with open(path, "w") as f:
    f.write(text.replace(ANCHOR, ANCHOR + RULE, 1))
print("patched: calculator float rule in default/hypr/apps/hexciri.lua")
