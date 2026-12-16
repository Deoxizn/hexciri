import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hyprland-window-minimize"

# Upstream #23346: focusing the workspace after a minimize warped the pointer.
# Disable cursor warps around that one dispatch (and restore the setting).
OLD = """# Focus would otherwise stay with the minimized window, and the next window
# opened would join it on the hidden workspace.
hyprctl dispatch "hl.dsp.focus({ workspace = \\"$WORKSPACE\\" })" >/dev/null
"""
NEW = """# Return focus to the original workspace without moving the pointer.
hyprctl eval "
  local focus = hl.dsp.focus({ workspace = \\"$WORKSPACE\\" })
  if hl.get_config('cursor.no_warps') then
    return hl.dispatch(focus)
  end

  hl.config({ cursor = { no_warps = true } })
  local ok, result = pcall(hl.dispatch, focus)
  hl.config({ cursor = { no_warps = false } })
  if not ok then
    error(result)
  end
  return result
" >/dev/null
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("minimize keeps the pointer: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): minimize pointer" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: minimize restores workspace focus without warping the pointer")
print("minimize pointer: done")
