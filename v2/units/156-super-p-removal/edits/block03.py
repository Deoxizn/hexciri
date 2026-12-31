#!/usr/bin/env python3
"""Unit 156 block03: Upstream #26054 — preserve widths when swapping maximized scrolling windows."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "default/hypr/bindings/tiling.lua"
raw = p.read_text(encoding="utf-8")

sentinel = "function o.swap_window(direction)"
if sentinel in raw:
    print("default/hypr/bindings/tiling.lua: already patched (#26054), skipping")
    sys.exit(0)

helper_anchor = "-- Each monitor has workspaces 1-10 of its own; see default/hypr/monitor-workspaces.lua.\n"
helper_code = '''local function should_swap_column(window, direction)
  local workspace = window and window.workspace
  local id = workspace and workspace.id
  if not id or id <= 0 or workspace.tiled_layout ~= "scrolling" or window.floating then
    return false
  end

  -- swapcol wraps at the edge, where a normal swap can reach another monitor.
  local column = window.layout and window.layout.column
  if not column then return false end

  local target = column.index + (direction == "l" and -1 or 1)
  local neighbor, maximized = false, false
  for _, other in ipairs(hl.get_workspace_windows(tostring(id))) do
    if not other.floating then
      local other_column = other.layout and other.layout.column
      maximized = maximized or other.fullscreen == 1
      neighbor = neighbor or (other_column and other_column.index == target)
    end
  end
  return neighbor and maximized
end

function o.swap_window(direction)
  local function swap()
    if should_swap_column(hl.get_active_window(), direction) then
      hl.dispatch(hl.dsp.layout("swapcol " .. direction))
    else
      hl.dispatch(hl.dsp.window.swap({ direction = direction }))
    end
  end

  o.bind_expressions[swap] = string.format("o.swap_window(%q)", direction)
  return swap
end

'''

bind_old = (
    'o.bind("SUPER + SHIFT + LEFT", "Swap window to the left", hl.dsp.window.swap({ direction = "l" }))\n'
    'o.bind("SUPER + SHIFT + RIGHT", "Swap window to the right", hl.dsp.window.swap({ direction = "r" }))\n'
)
bind_new = (
    'o.bind("SUPER + SHIFT + LEFT", "Swap window to the left", o.swap_window("l"))\n'
    'o.bind("SUPER + SHIFT + RIGHT", "Swap window to the right", o.swap_window("r"))\n'
)

if raw.count(helper_anchor) != 1:
    raise SystemExit(f"tiling.lua: expected 1 match for helper_anchor, got {raw.count(helper_anchor)}")
if raw.count(bind_old) != 1:
    raise SystemExit(f"tiling.lua: expected 1 match for bind_old, got {raw.count(bind_old)}")

raw = raw.replace(helper_anchor, helper_code + helper_anchor, 1)
raw = raw.replace(bind_old, bind_new, 1)
p.write_text(raw, encoding="utf-8")
print("patched: default/hypr/bindings/tiling.lua (#26054)")
