import sys

root = sys.argv[1]
fp = root + "/default/hypr/workspace-modes.lua"

# Upstream #23366: Hyprland rounds a fractionally scaled monitor size, so a
# floored usable area left tiled windows a pixel outside it.
EDITS = [
    (
        """-- The part of a monitor windows have to themselves, in the layout's own
-- coordinates.
""",
        """-- The part of a monitor windows have to themselves, in the layout's own
-- coordinates. Round like Hyprland so tiles at a fractionally scaled edge
-- still fit inside it.
""",
        "usable_area comment",
    ),
    (
        """  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)
""",
        """  local width = math.floor(monitor.width / monitor.scale + 0.5)
  local height = math.floor(monitor.height / monitor.scale + 0.5)
""",
        "usable_area rounds like Hyprland",
    ),
]

with open(fp) as f:
    s = f.read()
changed = 0
for old, new, label in EDITS:
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)
with open(fp, "w") as f:
    f.write(s)
print("fractional-scale usable area: %d edits applied" % changed)
