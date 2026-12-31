#!/usr/bin/env python3
"""Unit 217 block02: Upstream #26061 — bring back the arrangement for each set of displays."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

arr = fork / "default/hypr/monitor-arrangements.lua"
arr_content = '''-- Where monitors go beside each other, kept for each set of them.
--
-- A position only means something next to the other monitors: a laptop used at
-- two desks has a place at each. So a state file holds an arrangement for each
-- set of monitors arranged in the display panel, one per line: a monitor's
-- identity (see monitor-workspaces), position and size in the layout, then the
-- next monitor's. It comes back when the same monitors are connected again.
--
-- Monitors never arranged together take the closest arrangement, or each its
-- own last position. Those can overlap, or be apart where a monitor between
-- them is missing, and the pointer only crosses where two monitors touch. So
-- one that wouldn't touch the others goes to their right.

local paths = require("default.hypr.paths")

local STATE_FILE = paths.state_home .. "/hexciri/monitors/arrangements"

local M = {}

local function load()
  local arrangements = {}

  local file = io.open(STATE_FILE, "r")
  if not file then
    return arrangements
  end

  for line in file:lines() do
    local arrangement = { line = line, places = {}, count = 0 }
    for identity, x, y, width, height in line:gmatch("([^\\t]+)\\t(%-?%d+)x(%-?%d+)\\t(%d+)x(%d+)") do
      arrangement.places[identity] = { x = tonumber(x), y = tonumber(y), width = tonumber(width), height = tonumber(height) }
      arrangement.count = arrangement.count + 1
    end
    arrangements[#arrangements + 1] = arrangement
  end

  file:close()
  return arrangements
end

-- A monitor's width and height in the layout, in logical pixels, once it runs
-- with the settings given.
local function layout_size(monitor, settings)
  local width, height = (settings.mode or ""):match("^(%d+)x(%d+)")
  local scale = settings.scale or monitor.scale or 1
  width = math.floor((tonumber(width) or monitor.width or 0) / scale + 0.5)
  height = math.floor((tonumber(height) or monitor.height or 0) / scale + 0.5)

  if (settings.transform or monitor.transform or 0) % 2 == 1 then
    return height, width
  end
  return width, height
end

-- The monitors in the layout, which leaves out mirrors: where each is now, its
-- size with its saved settings, and its own last position, if it was ever
-- arranged.
local function connected(settings, identities)
  local monitors = {}

  for _, monitor in ipairs(hl.get_monitors()) do
    local identity = identities[monitor.name]
    if identity then
      local saved = settings[identity] or {}
      local x, y = (saved.position or ""):match("^(-?%d+)x(-?%d+)$")
      local width, height = layout_size(monitor, saved)
      monitors[#monitors + 1] = {
        name = monitor.name, identity = identity, order = #monitors,
        now = { x = monitor.x, y = monitor.y },
        x = tonumber(x), y = tonumber(y), width = width, height = height,
      }
    end
  end

  return monitors
end

-- Whether a monitor shares an edge with one of the others and covers none.
local function joins(monitor, others)
  local joined = #others == 0

  for _, other in ipairs(others) do
    -- The space between the two, or how far they overlap when negative.
    local across = math.max(monitor.x, other.x) - math.min(monitor.x + monitor.width, other.x + other.width)
    local down = math.max(monitor.y, other.y) - math.min(monitor.y + monitor.height, other.y + other.height)
    if across < 0 and down < 0 then
      return false
    end
    joined = joined or (math.max(across, down) == 0 and across ~= down)
  end

  return joined
end

-- The one furthest to the right, and the top one of several.
local function rightmost(monitors)
  local right = monitors[1]
  for _, monitor in ipairs(monitors) do
    local further = monitor.x + monitor.width - right.x - right.width
    if further > 0 or (further == 0 and monitor.y < right.y) then
      right = monitor
    end
  end
  return right
end

-- The first of the monitors waiting that touches those already placed. One moved
-- along with another's new size can miss or cover its neighbour that way, so it
-- also tries going only across, only down, and staying where it was.
local function next_beside(placed, waiting)
  for spot = 1, 4 do
    for index, monitor in ipairs(waiting) do
      monitor.x, monitor.y = monitor.spots[spot].x, monitor.spots[spot].y
      if joins(monitor, placed) then
        return index
      end
    end
  end
end

-- Where the monitors go by an arrangement: to their places in it, and those it
-- doesn't have to their own last position. One that changed size since moves
-- those past its right and bottom edges by as much, as
-- hexciri-hyprland-monitor-layout does, so monitors that touched still do.
-- Also returns whether nothing changed: the same monitors at the same sizes.
local function arrange(monitors, arrangement)
  local waiting, unchanged = {}, arrangement.count == #monitors

  for _, monitor in ipairs(monitors) do
    local place = arrangement.places[monitor.identity]
    local from = place or monitor
    local x, y = from.x, from.y
    if place then
      for _, other in ipairs(monitors) do
        local was = arrangement.places[other.identity]
        if was and other ~= monitor then
          x = x + (place.x >= was.x + was.width and other.width - was.width or 0)
          y = y + (place.y >= was.y + was.height and other.height - was.height or 0)
        end
      end
    end

    unchanged = unchanged and place and place.width == monitor.width and place.height == monitor.height
    -- One without a saved position of its own stays where Hyprland or
    -- hypr/monitors.lua puts it, even if it was there when these were arranged.
    if monitor.x then
      waiting[#waiting + 1] = {
        identity = monitor.identity, now = monitor.now, order = monitor.order,
        rank = not place and 2 or (x ~= from.x or y ~= from.y) and 1 or 0,
        x = x, y = y, width = monitor.width, height = monitor.height,
        spots = { { x = x, y = y }, { x = x, y = from.y }, { x = from.x, y = y }, from },
      }
    end
  end
  table.sort(waiting, function(a, b)
    for _, key in ipairs({ "rank", "x", "y" }) do
      if a[key] ~= b[key] then
        return a[key] < b[key]
      end
    end
    return a.order < b.order
  end)

  -- First those that weren't moved along, from the left, each stays where it
  -- touches those already placed. When none does, the next one goes to their
  -- right, at its own height if it can.
  local placed = {}
  while #waiting > 0 do
    local index = unchanged and 1 or next_beside(placed, waiting)
    local monitor = table.remove(waiting, index or 1)
    if not index then
      local right = rightmost(placed)
      monitor.x = right.x + right.width
      if not joins(monitor, placed) then
        monitor.y = right.y
      end
    end
    placed[#placed + 1] = monitor
  end

  return placed, unchanged
end

-- How many monitors are already placed like this beside each other.
local function in_place(placed)
  local most, shifts = 0, {}
  for _, monitor in ipairs(placed) do
    local shift = ("%d,%d"):format(monitor.now.x - monitor.x, monitor.now.y - monitor.y)
    shifts[shift] = (shifts[shift] or 0) + 1
    most = math.max(most, shifts[shift])
  end
  return most
end

-- Where each connected monitor that was ever arranged goes, by its identity.
-- Also returns how many of those there are, and how many monitors in all.
function M.places(settings, identities)
  local monitors = connected(settings, identities)

  -- Take the arrangement with the most of them, then the fewest others, then
  -- the most in place, then the latest. Once it has moved them, all of them are
  -- in place, so the next look takes it again and two never take turns.
  local placed, unchanged = arrange(monitors, { places = {}, count = 0 })
  local best_score = 0
  for _, arrangement in ipairs(load()) do
    local shared = 0
    for _, monitor in ipairs(monitors) do
      shared = shared + (arrangement.places[monitor.identity] and 1 or 0)
    end

    if shared > 1 then
      local candidate, same = arrange(monitors, arrangement)
      local score = shared * 10000 - (arrangement.count - shared) * 100 + in_place(candidate)
      if score >= best_score then
        placed, unchanged, best_score = candidate, same, score
      end
    end
  end

  -- Hyprland puts a monitor that was never arranged to the right of these, at
  -- the top, but never left of 0. When the rightmost isn't beside it there,
  -- move them all until it is.
  local right, across, down = rightmost(placed), 0, 0
  for _, monitor in ipairs(right and not unchanged and monitors or {}) do
    local edge = right.x + right.width
    if not monitor.x and monitor.now.x == math.max(edge, 0) and monitor.now.y == 0 then
      across = math.min(edge, 0)
      if right.y >= monitor.height or right.y + right.height <= 0 then
        down = right.y
      end
    end
  end

  local places = {}
  for _, monitor in ipairs(placed) do
    places[monitor.identity] = ("%dx%d"):format(monitor.x - across, monitor.y - down)
  end
  return places, #placed, #monitors
end

-- Save where the monitors are as the arrangement for exactly these. Hyprland
-- moves them with its next frame, so `moved` has the positions just given out,
-- by port.
function M.save(settings, identities, moved)
  local monitors = connected(settings, identities)
  if #monitors < 2 then
    return
  end

  local present, fields = {}, {}
  for index, monitor in ipairs(monitors) do
    local position = moved[monitor.name] or ("%dx%d"):format(monitor.now.x, monitor.now.y)
    present[monitor.identity] = true
    fields[index] = ("%s\\t%s\\t%dx%d"):format(monitor.identity, position, monitor.width, monitor.height)
  end

  local lines = {}
  for _, arrangement in ipairs(load()) do
    local same = arrangement.count == #monitors
    for identity in pairs(arrangement.places) do
      same = same and present[identity]
    end
    if not same then
      lines[#lines + 1] = arrangement.line
    end
  end
  lines[#lines + 1] = table.concat(fields, "\\t")

  -- Replace the file only with a complete one, so a full disk keeps the old.
  local written = STATE_FILE .. ".new"
  local file = io.open(written, "w")
  if file and file:write(table.concat(lines, "\\n"), "\\n") and file:close() then
    os.rename(written, STATE_FILE)
  else
    os.remove(written)
  end
end

return M
'''
if not arr.exists() or arr.read_text(encoding="utf-8") != arr_content:
    arr.write_text(arr_content, encoding="utf-8")
    print("patched: default/hypr/monitor-arrangements.lua (#26061)")
else:
    print("default/hypr/monitor-arrangements.lua: already patched (#26061), skipping")


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26061), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#26061)")


patch_file(
    "default/hypr/monitor-settings.lua",
    [
        (
            'local paths = require("default.hypr.paths")\n',
            'local arrangements = require("default.hypr.monitor-arrangements")\n'
            'local paths = require("default.hypr.paths")\n',
        ),
        (
            "local positioned = {}\n\n"
            "local function matches(monitor, saved)\n"
            "  if saved.scale and math.abs((monitor.scale or 0) - saved.scale) > 0.001 then\n"
            "    return false\n"
            "  end\n\n"
            "  if saved.position then\n"
            '    local x, y = saved.position:match("^(-?%d+)x(-?%d+)$")\n'
            "    if positioned[monitor.name] ~= saved.position or tonumber(x) ~= monitor.x or tonumber(y) ~= monitor.y then\n"
            "      return false\n"
            "    end\n"
            "  end\n",
            "local positioned = {}\n\n"
            "local function is_at(monitor, position)\n"
            '  local x, y = position:match("^(-?%d+)x(-?%d+)$")\n'
            "  return tonumber(x) == monitor.x and tonumber(y) == monitor.y\n"
            "end\n\n"
            "local function in_position(monitor, position)\n"
            "  return positioned[monitor.name] == position and is_at(monitor, position)\n"
            "end\n\n"
            "-- Whether monitors are on their way to a new position, next to one that was\n"
            "-- never arranged.\n"
            "local moving = false\n\n"
            "-- Whether a monitor already runs at its saved mode, position and scale.\n"
            "local function matches(monitor, saved)\n"
            "  if saved.scale and math.abs((monitor.scale or 0) - saved.scale) > 0.001 then\n"
            "    return false\n"
            "  end\n\n"
            "  if saved.position and not in_position(monitor, saved.position) then\n"
            "    return false\n"
            "  end\n",
        ),
        (
            "  local identities = o.workspaces.identities()\n"
            "  for _, monitor in ipairs(hl.get_monitors()) do\n"
            "    local saved = settings[identities[monitor.name]]\n"
            "    if not monitor.is_mirror and saved and (not only or monitor.name == only)\n"
            "        and (loading or not matches(monitor, saved)) then\n"
            "      hl.monitor(rule(monitor.name, saved))\n"
            "      positioned[monitor.name] = saved.position\n"
            "    end\n"
            "  end\n\n"
            "  set_gdk_scale(settings, identities)\n"
            "  reload_if_replaced(settings, identities)\n"
            "end\n",
            "  local identities = o.workspaces.identities()\n"
            "  -- Only monitors with a saved position get a place, so all of these have settings.\n"
            "  local places, arranged, connected = arrangements.places(settings, identities)\n"
            "  for identity, position in pairs(places) do\n"
            "    settings[identity].position = position\n"
            "  end\n\n"
            "  moving = false\n"
            "  for _, monitor in ipairs(hl.get_monitors()) do\n"
            "    local saved = settings[identities[monitor.name]]\n"
            "    if not monitor.is_mirror and saved then\n"
            "      local check = not only or monitor.name == only\n"
            "      local misplaced = connected > 1 and saved.position and not in_position(monitor, saved.position)\n"
            "      if misplaced or (check and (loading or not matches(monitor, saved))) then\n"
            "        hl.monitor(rule(monitor.name, saved))\n"
            "        positioned[monitor.name] = saved.position\n"
            "        moving = moving or (misplaced and arranged < connected and not is_at(monitor, saved.position))\n"
            "      end\n"
            "    end\n"
            "  end\n\n"
            "  set_gdk_scale(settings, identities)\n"
            "  reload_if_replaced(settings, identities)\n"
            "end\n\n"
            "-- Remember how the connected monitors are arranged, after the display panel\n"
            "-- `moved` them: the position given to each, by port.\n"
            "function M.remember(moved)\n"
            "  arrangements.save(load(), o.workspaces.identities(), moved)\n"
            "end\n",
        ),
        (
            'hl.on("monitor.removed", function(monitor)\n'
            "  if monitor and monitor.name then\n"
            "    positioned[monitor.name] = nil\n"
            "  end\n"
            '  hl.timer(M.update_gdk_scale, { type = "oneshot", timeout = 1 })\n'
            "end)\n",
            "-- Only move monitors to their places, without checking their other settings.\n"
            "local function move()\n"
            '  M.apply(false, "")\n'
            "end\n\n"
            "-- Hyprland moves monitors with its next frame, and then places the ones never\n"
            "-- arranged beside them. Where those end up can take another move.\n"
            'hl.on("monitor.layout_changed", function()\n'
            "  if moving then\n"
            "    move()\n"
            "  end\n"
            "end)\n\n"
            "-- The removed monitor is still listed during teardown; move the remaining\n"
            "-- monitors once teardown has returned.\n"
            'hl.on("monitor.removed", function(monitor)\n'
            "  if monitor and monitor.name then\n"
            "    positioned[monitor.name] = nil\n"
            "  end\n"
            '  hl.timer(move, { type = "oneshot", timeout = 1 })\n'
            "end)\n",
        ),
    ],
    "function M.remember(",
)

patch_file(
    "bin/hexciri-hyprland-monitor-clamshell",
    [
        (
            '  hyprctl eval "hl.monitor({ output = \\"$INTERNAL\\", ${enable}mode = \\"$mode\\", position = \\"$position\\", scale = $scale })" >/dev/null 2>&1 || true\n',
            "  # The position is the last one saved, at whichever desk, so let\n"
            "  # monitor-settings.lua move the panel to its place among the monitors here.\n"
            '  hyprctl eval "hl.monitor({ output = \\"$INTERNAL\\", ${enable}mode = \\"$mode\\", position = \\"$position\\", scale = $scale }) if o.monitor_settings then o.monitor_settings.apply(false, \\"$INTERNAL\\") end" >/dev/null 2>&1 || true\n',
        ),
    ],
    "o.monitor_settings.apply",
)

patch_file(
    "bin/hexciri-hyprland-monitor-layout",
    [
        (
            "expr=\"\"\n",
            "expr=\"\"\nmoved=\"\"\n",
        ),
        (
            '  positions+=("$position")\n',
            '  positions+=("$position")\n  moved+="[\\"$name\\"] = \\"$position\\", "\n',
        ),
        (
            '  hexciri-hyprland-monitor-persist "${names[i]}" "$scale" "" "${positions[i]}"\n'
            "done\n",
            '  hexciri-hyprland-monitor-persist "${names[i]}" "$scale" "" "${positions[i]}"\n'
            "done\n\n"
            'hyprctl eval "if o.monitor_settings and o.monitor_settings.remember then o.monitor_settings.remember({ $moved}) end" >/dev/null 2>&1 || true\n',
        ),
    ],
    "o.monitor_settings.remember",
)

patch_file(
    "bin/hexciri-hyprland-monitor-resolution",
    [
        (
            '  hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", mode = \\"$mode\\", position = \\"auto\\", scale = $scale })" >/dev/null\n',
            '  hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", mode = \\"$mode\\", scale = $scale })" >/dev/null\n',
        ),
    ],
    'mode = \\"$mode\\", scale = $scale',
)

patch_file(
    "bin/hexciri-hyprland-monitor-rotate",
    [
        (
            '  hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", mode = \\"$mode\\", position = \\"auto\\", scale = $scale, transform = $transform })" >/dev/null\n',
            '  hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", mode = \\"$mode\\", scale = $scale, transform = $transform })" >/dev/null\n',
        ),
    ],
    'mode = \\"$mode\\", scale = $scale, transform = $transform',
)

patch_file(
    "bin/hexciri-hyprland-monitor-scaling",
    [
        (
            '    hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", mode = \\"$mode\\", position = \\"auto\\", scale = $new_scale })" >/dev/null\n',
            '    hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", mode = \\"$mode\\", scale = $new_scale })" >/dev/null\n',
        ),
    ],
    'mode = \\"$mode\\", scale = $new_scale',
)
