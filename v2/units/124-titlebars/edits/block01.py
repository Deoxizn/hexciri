import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/workspace-modes.lua"

# hunk 1 (eb3bc1d86, fe3d72194): -- mode floated it or it was floating already. Shadows and full opacity follow
OLD_0 = r"""-- plugged in performs, none of which a table on this side would do.
--
-- Every window on a floating workspace also carries a second tag, whether the
-- mode floated it or it was floating already. Titlebars, shadows, and full
-- opacity follow that tag, so a dialog on a floating workspace can be dragged by
-- its titlebar too, and a window carried out to a tiled one loses it.

require("default.hypr.helpers")
local paths = require("default.hypr.paths")
"""

NEW_0 = r"""-- plugged in performs, none of which a table on this side would do.
--
-- Every window on a floating workspace also carries a second tag, whether the
-- mode floated it or it was floating already. Shadows and full opacity follow
-- that tag, so a window carried out to a tiled workspace loses them.
--
-- Titlebars are not tied to the mode: every floating window gets one, on any
-- workspace, so a dialog or a window floated with Super + T can be dragged by
-- it too.

require("default.hypr.helpers")
local paths = require("default.hypr.paths")
"""

# hunk 2 (eb3bc1d86, fe3d72194): local TITLEBAR_TAG = "hexciri-titlebar"
OLD_1 = r"""local OPEN_RULE = "hexciri-floating-open-"
local LAST_WORKSPACE = 2147483647
local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
local TITLEBAR_HEIGHT = 30
local CASCADE_STEP = 36
local CASCADE_SLOTS = 4
"""

NEW_1 = r"""local OPEN_RULE = "hexciri-floating-open-"
local LAST_WORKSPACE = 2147483647
local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
local TITLEBAR_TAG = "hexciri-titlebar"
local TITLEBAR_HEIGHT = 30
local CASCADE_STEP = 36
local CASCADE_SLOTS = 4
"""

# hunk 3 (eb3bc1d86, fe3d72194): }
OLD_2 = r"""  }
end

-- Titlebars come from hexciri-hyprland-titlebars, loaded once something floats.
-- The plugin reloads the config once it is in, which is the pass that finds its
-- options here. Its options reset on every load, so it draws nothing until enabled.
local function titlebars_installed()
  local file = io.open(TITLEBARS, "r")
  if not file then
"""

NEW_2 = r"""  }
end

-- Titlebars come from hexciri-hyprland-titlebars, loaded on every config load.
-- The plugin reloads the config once it is in, which is the pass that finds its
-- options here. Its options reset on every load, so it draws nothing until enabled.
--
-- The plugin draws a bar only on a floating window with its tag, and every
-- window carries the tag, so tiling a window takes its titlebar away and
-- floating it brings it back.
local function titlebars_installed()
  local file = io.open(TITLEBARS, "r")
  if not file then
"""

# hunk 4 (eb3bc1d86, fe3d72194): local colors = theme_colors()
OLD_3 = r"""
  local colors = theme_colors()
  local window = [[window = "address:%WINDOW%"]]

  hl.config({
    plugin = {
"""

NEW_3 = r"""
  local colors = theme_colors()
  local window = [[window = "address:%WINDOW%"]]
  local has_app_icon = hl.get_config("plugin.hyprbars.bar_app_icon") ~= nil

  hl.config({
    plugin = {
"""

# hunk 5 (eb3bc1d86, fe3d72194): plugin = {
OLD_4 = r"""    plugin = {
      hyprbars = {
        enabled = true,
        workspace_tag = WORKSPACE_TAG,
        bar_height = TITLEBAR_HEIGHT,
        bar_color = colors.titlebar,
        col = { text = colors.foreground },
"""

NEW_4 = r"""    plugin = {
      hyprbars = {
        enabled = true,
        workspace_tag = TITLEBAR_TAG,
        bar_height = TITLEBAR_HEIGHT,
        bar_color = colors.titlebar,
        col = { text = colors.foreground },
"""

# hunk 6 (eb3bc1d86, fe3d72194): bar_text_size = 12,
OLD_5 = r"""        bar_text_size = 12,
        bar_text_weight = "normal",
        bar_text_align = "left",
        bar_buttons_alignment = "right",
        bar_part_of_window = true,
        bar_precedence_over_border = true,
"""

NEW_5 = r"""        bar_text_size = 12,
        bar_text_weight = "normal",
        bar_text_align = "left",
        bar_title_enabled = not has_app_icon,
        -- During an upgrade the loaded plugin can predate this option.
        bar_app_icon = has_app_icon or nil,
        bar_buttons_alignment = "right",
        bar_part_of_window = true,
        bar_precedence_over_border = true,
"""

# hunk 7 (eb3bc1d86, fe3d72194): },
OLD_6 = r"""    },
  })

  -- A titlebar over an app's own frame would be a second header.
  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = true })

  -- The titlebars draw each shape themselves, in one frame with one stroke. The
  -- icon is the text a plugin from before the shapes shows in its place. A
"""

NEW_6 = r"""    },
  })

  hl.window_rule({ match = { class = ".*" }, tag = "+" .. TITLEBAR_TAG })

  -- A titlebar over an app's own frame would be a second header, and overlays
  -- meant to sit on top of everything else stay bare.
  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { tag = "pip" }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { class = "^WebcamOverlay-(small|medium|large)$" }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { class = "^Hermes$", title = "^Hermes HUD$" }, ["hyprbars:no_bar"] = true })

  -- The titlebars draw each shape themselves, in one frame with one stroke. The
  -- icon is the text a plugin from before the shapes shows in its place. A
"""

# hunk 8 (eb3bc1d86, fe3d72194): (deletion)
OLD_7 = r"""  end
end

-- Hyprland unloads a plugin the config stops asking for, and bringing this one
-- back costs a cascade of reloads, so once in it stays asked for all session.
local function titlebars_loaded()
  for _, plugin in ipairs(hl.get_loaded_plugins and hl.get_loaded_plugins() or {}) do
    if plugin.name == "hyprbars" then
      return true
    end
  end

  return false
end

-- Runs once every saved mode has loaded. A reload is a fresh start on this side
-- but not for the windows, so each one is brought in line with the modes as they
-- now stand: moving the default away from floating has to give back what it
"""

NEW_7 = r"""  end
end

-- Runs once every saved mode has loaded. A reload is a fresh start on this side
-- but not for the windows, so each one is brought in line with the modes as they
-- now stand: moving the default away from floating has to give back what it
"""

# hunk 9 (eb3bc1d86, fe3d72194): if anything_floats() then
OLD_8 = r"""
  if anything_floats() then
    set_up_floating()
  elseif titlebars_loaded() and titlebars_installed() then
    hl.plugin.load(TITLEBARS)
  end
end

-- What floating workspaces need on top of the rest of the config: shadows,
-- opaque windows, and titlebars. Run while the config loads when something
-- floats already, and otherwise the moment a workspace starts floating, so
-- Super + L brings titlebars without reloading Hyprland.
set_up_floating = function()
  if floating_ready then
    return
"""

NEW_8 = r"""
  if anything_floats() then
    set_up_floating()
  end

  titlebars()
end

-- What floating workspaces need on top of the rest of the config: shadows and
-- opaque windows. Run while the config loads when something floats already,
-- and otherwise the moment a workspace starts floating, so Super + L brings
-- them without reloading Hyprland.
set_up_floating = function()
  if floating_ready then
    return
"""

# hunk 10 (eb3bc1d86, fe3d72194): else
OLD_9 = r"""  else
    o.window({ tag = WORKSPACE_TAG }, { opacity = "1.0 override 1.0 override" })
  end

  titlebars()
end

return M
"""

NEW_9 = r"""  else
    o.window({ tag = WORKSPACE_TAG }, { opacity = "1.0 override 1.0 override" })
  end
end

return M
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.124.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = 'local TITLEBAR_TAG = "hexciri-titlebar"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '        bar_title_enabled = not has_app_icon,'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: workspace-modes.lua titlebars everywhere")
else:
    print("default/hypr/workspace-modes.lua already present, skipping")
