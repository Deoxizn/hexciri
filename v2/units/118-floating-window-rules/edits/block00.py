import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/workspace-modes.lua"

OLD_CONSTANTS_ANCHOR = """local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
"""

NEW_CONSTANTS = """local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
local TITLEBAR_HEIGHT = 30
local CASCADE_STEP = 36
local CASCADE_SLOTS = 4
local IN_PLACE_INSET = 10
local LONE_SHARE = 0.8
"""

OLD_PLACE = """-- A window the mode floats opens at a comfortable size in the middle of its
-- monitor, each one stepped from the last so a workspace floated all at once does
-- not leave every window stacked exactly on the one beneath it.
local function place(window)
  local monitor = window.monitor
  if not monitor or not monitor.width then
    return
  end

  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)

  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end

  local reserved = monitor.reserved or {}
  width = width - (reserved.left or 0) - (reserved.right or 0)
  height = height - (reserved.top or 0) - (reserved.bottom or 0)

  hl.dispatch(hl.dsp.window.resize({
    x = math.min(1100, math.floor(width * 0.64)),
    y = math.min(760, math.floor(height * 0.68)),
    relative = false,
    window = window,
  }))
  hl.dispatch(hl.dsp.window.center({ window = window }))

  cascade = (cascade + 1) % 5
  hl.dispatch(hl.dsp.window.move({ x = cascade * 24 - 48, y = cascade * 24 - 48, relative = true, window = window }))
end
"""

NEW_PLACE = """-- How far a cascaded window sits from the centre of its monitor, each one a
-- step down and to the right of the last. A step clears the titlebar of the
-- window beneath. The cascade starts at the centre and only goes down: a step
-- up would lift the titlebar under the bar on a short screen.
local function cascade_offset()
  return cascade * CASCADE_STEP
end

-- The part of a monitor windows have to themselves, in the layout's own
-- coordinates.
local function usable_area(monitor)
  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)

  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end

  local reserved = monitor.reserved or {}
  return {
    x = (monitor.x or 0) + (reserved.left or 0),
    y = (monitor.y or 0) + (reserved.top or 0),
    width = width - (reserved.left or 0) - (reserved.right or 0),
    height = height - (reserved.top or 0) - (reserved.bottom or 0),
  }
end

-- A workspace floated with windows on it keeps its arrangement: each window
-- comes loose where it was tiled, drawn in a little and lowered to make room
-- for its titlebar, so nothing lands on top of anything else.
--
-- That only holds for a window sharing the screen. One that had nearly all of
-- it -- alone, as a full column, or just carried in to a workspace where
-- nothing else is tiled -- and one not wholly in view take a comfortable size
-- in the middle instead, stepped from the last so they do not stack exactly on
-- each other.
local function place(window, spot)
  local monitor = window.monitor
  if not monitor or not monitor.width then
    return
  end

  local area = usable_area(monitor)
  local in_view = spot.x >= area.x and spot.x + spot.width <= area.x + area.width
    and spot.y >= area.y and spot.y + spot.height <= area.y + area.height
  local fills = spot.width > area.width * LONE_SHARE and spot.height > area.height * LONE_SHARE

  if in_view and not fills then
    local titlebar = hl.plugin and hl.plugin.hyprbars and TITLEBAR_HEIGHT or 0
    hl.dispatch(hl.dsp.window.resize({
      x = spot.width - IN_PLACE_INSET * 2,
      y = spot.height - IN_PLACE_INSET * 2 - titlebar,
      relative = false,
      window = window,
    }))
    hl.dispatch(hl.dsp.window.move({
      x = spot.x + IN_PLACE_INSET,
      y = spot.y + IN_PLACE_INSET + titlebar,
      relative = false,
      window = window,
    }))
    return
  end

  hl.dispatch(hl.dsp.window.resize({
    x = math.min(1100, math.floor(area.width * 0.64)),
    y = math.min(760, math.floor(area.height * 0.68)),
    relative = false,
    window = window,
  }))
  hl.dispatch(hl.dsp.window.center({ window = window }))

  local step = cascade_offset()
  hl.dispatch(hl.dsp.window.move({ x = step, y = step, relative = true, window = window }))
  cascade = (cascade + 1) % CASCADE_SLOTS
end
"""

OLD_FLOAT = """-- Every tiled window is claimed before any of them is floated: floating one
-- member of a group floats the rest, and a single pass would then find those
-- already floating and leave them to be stranded when the mode ends.
local function float_for_mode(windows)
  local claiming = {}

  for _, window in ipairs(windows) do
    set_on_floating_workspace(window, true)

    if not window.floating and (window.fullscreen or 0) == 0 then
      set_claimed(window, true)
      table.insert(claiming, window)
    end
  end

  for _, window in ipairs(claiming) do
    set_floating(window, true)
    place(window)
  end
end
"""

NEW_FLOAT = """-- Every tiled window is claimed before any of them is floated: floating one
-- member of a group floats the rest, and a single pass would then find those
-- already floating and leave them to be stranded when the mode ends. Each
-- one's tiled spot is read then too, as the rest of the workspace is laid out
-- again each time a window leaves it.
local function float_for_mode(windows)
  local claiming = {}

  for _, window in ipairs(windows) do
    set_on_floating_workspace(window, true)

    if not window.floating and (window.fullscreen or 0) == 0 then
      set_claimed(window, true)
      table.insert(claiming, {
        window = window,
        spot = { x = window.at.x, y = window.at.y, width = window.size.x, height = window.size.y },
      })
    end
  end

  for _, claim in ipairs(claiming) do
    set_floating(claim.window, true)
    place(claim.window, claim.spot)
  end
end
"""

OLD_OPEN_POSITION = """local function open_position()
  local step = cascade * 24 - 48
  return string.format("(monitor_w-%s)/2+(%d) (monitor_h-%s)/2+(%d)", OPEN_WIDTH, step, OPEN_HEIGHT, step)
end
"""

NEW_OPEN_POSITION = """local function open_position()
  local step = cascade_offset()
  return string.format("(monitor_w-%s)/2+(%d) (monitor_h-%s)/2+(%d)", OPEN_WIDTH, step, OPEN_HEIGHT, step)
end
"""

# Post-patch-117 text: claim_opened already uses o.has_tag with "% 5".
OLD_CLAIM = """local function claim_opened(window)
  if o.has_tag(window, OPENED_TAG) then
    set_claimed(window, true)
    -- The next window the rule opens steps on from this one.
    cascade = (cascade + 1) % 5
    sync_open_rules()
  end
end
"""

NEW_CLAIM = """local function claim_opened(window)
  if o.has_tag(window, OPENED_TAG) then
    set_claimed(window, true)
    -- The next window the rule opens steps on from this one.
    cascade = (cascade + 1) % CASCADE_SLOTS
    sync_open_rules()
  end
end
"""

OLD_BAR_HEIGHT = """        bar_height = 30,
"""

NEW_BAR_HEIGHT = """        bar_height = TITLEBAR_HEIGHT,
"""

OLD_INACTIVE_BUTTON = """        inactive_button_color = colors.titlebar,
"""

OLD_BUTTONS = """  for _, button in ipairs({
    { icon = "×", action = "hyprctl dispatch 'hl.dsp.window.close({ " .. window .. " })'" },
    { icon = "□", action = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \\"maximized\\", action = \\"toggle\\", " .. window .. " })'" },
    -- Minimized windows wait in the dock, which brings them back.
    { icon = "−", action = "hexciri-hyprland-window-minimize %WINDOW%" },
  }) do
    hl.plugin.hyprbars.add_button({
      bg_color = colors.titlebar,
      fg_color = colors.foreground,
      size = 20,
      icon = button.icon,
      action = button.action,
    })
  end
"""

NEW_BUTTONS = """  -- The titlebars draw each shape themselves, in one frame with one stroke. The
  -- icon is the text a plugin from before the shapes shows in its place. A
  -- button has no face of its own: one in the bar's color is a second layer of
  -- it, which shows as a box wherever the window isn't fully opaque.
  for _, button in ipairs({
    { icon = "×", shape = "close", action = "hyprctl dispatch 'hl.dsp.window.close({ " .. window .. " })'" },
    -- Tiling takes the titlebar away, so Super + T is the way back.
    { icon = "◫", shape = "tile", action = "hexciri-hyprland-window-tile %WINDOW%" },
    { icon = "□", shape = "maximize", action = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \\"maximized\\", action = \\"toggle\\", " .. window .. " })'" },
    -- Minimized windows wait in the dock, which brings them back.
    { icon = "−", shape = "minimize", action = "hexciri-hyprland-window-minimize %WINDOW%" },
  }) do
    hl.plugin.hyprbars.add_button({
      bg_color = "rgba(00000000)",
      fg_color = colors.foreground,
      size = 20,
      icon = button.icon,
      shape = button.shape,
      action = button.action,
    })
  end
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".workspace-modes.118.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [
    ("constants", OLD_CONSTANTS_ANCHOR, NEW_CONSTANTS),
    ("place", OLD_PLACE, NEW_PLACE),
    ("float_for_mode", OLD_FLOAT, NEW_FLOAT),
    ("open_position", OLD_OPEN_POSITION, NEW_OPEN_POSITION),
    ("claim_opened", OLD_CLAIM, NEW_CLAIM),
    ("bar_height", OLD_BAR_HEIGHT, NEW_BAR_HEIGHT),
    ("buttons", OLD_BUTTONS, NEW_BUTTONS),
]

# The constants pair's old anchor is the first line of its new text, so
# whole-block presence cannot tell applied from pristine there: use
# distinct markers instead.
NEW_MARKERS = [
    "local CASCADE_SLOTS = 4\n",
    "local function place(window, spot)",
    "spot = { x = window.at.x",
    "local step = cascade_offset()",
    "cascade = (cascade + 1) % CASCADE_SLOTS",
    "bar_height = TITLEBAR_HEIGHT,",
    'shape = "tile"',
]
OLD_BLOCKS = [OLD_PLACE, OLD_FLOAT, OLD_OPEN_POSITION, OLD_CLAIM, OLD_BAR_HEIGHT, OLD_BUTTONS]

if (all(m in raw for m in NEW_MARKERS)
        and all(b not in raw for b in OLD_BLOCKS)
        and OLD_INACTIVE_BUTTON not in raw
        and "cascade * 24 - 48" not in raw):
    print("workspace-modes.lua already present, skipping")
    sys.exit(0)

# A half-applied tree is a drifted tree: die instead of mixing states.
PIN_CLAIM = """local function claim_opened(window)
  for _, tag in ipairs(window.tags or {}) do
"""
if PIN_CLAIM in raw:
    _die("workspace-modes.lua still has the pre-patch-117 claim_opened, run patch 117 first")
if any(m in raw for m in NEW_MARKERS) or any(b not in raw for b in OLD_BLOCKS):
    _die("workspace-modes.lua is half-applied, live file drifted")

out = raw
for name, old, new in pairs:
    if out.count(old) != 1:
        _die("workspace-modes.lua %s anchor occurs %d times, want exactly 1" % (name, out.count(old)))
    out = out.replace(old, new, 1)

# inactive_button_color is a single-line delete, not a pair.
if out.count(OLD_INACTIVE_BUTTON) != 1:
    _die("workspace-modes.lua inactive_button_color anchor occurs %d times, want exactly 1" % out.count(OLD_INACTIVE_BUTTON))
out = out.replace(OLD_INACTIVE_BUTTON, "", 1)

_atomic_write(target, out)
print("patched: workspace-modes.lua floating rules (place/cascade/titlebar buttons)")
