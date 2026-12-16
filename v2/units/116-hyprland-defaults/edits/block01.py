import sys

root = sys.argv[1]
fp = root + "/default/hypr/glass.lua"

# Upstream #23313: Animations Off means no blur either. A blur costs every
# frame even when nothing animates, so Glassy's blur follows the toggle.
# Hexciri keeps its toggles under ~/.local/state/hexciri, not omarchy.
EDITS = [
    (
        """-- Frosted glass from the glassy Starship (#14726), shared by Glassy windows and
-- the Glassy bar: whatever is behind a see-through surface is blurred.
return function()
""",
        """-- Frosted glass from the glassy Starship (#14726), shared by Glassy windows and
-- the Glassy bar: whatever is behind a see-through surface is blurred.
local paths = require("default.hypr.paths")

return function()
""",
        "glass.lua loads the paths helper",
    ),
    (
        """  hl.config({
    decoration = {
      blur = {
        enabled = true,
""",
        """  -- Animations Off means no blur either: it costs every frame even
  -- when nothing animates (#23313).
  local no_animations_flag = io.open(paths.state_home .. "/hexciri/toggles/hypr/no-animations.lua", "r")
  local animations_off = no_animations_flag ~= nil
  if no_animations_flag then
    no_animations_flag:close()
  end

  hl.config({
    decoration = {
      blur = {
        enabled = not animations_off,
""",
        "glass.lua keeps blur off with animations off",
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
print("glassy blur follows animations: %d edits applied" % changed)
