import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Upstream #25166: theme.toml [windows.titlebar] and [windows.frame].
edit("default/hypr/helpers.lua",
     '''  local content = file:read("*a")
  file:close()
  return content
end

-- Where nested() reads this process's launch environment, status and cgroup.
''',
     '''  local content = file:read("*a")
  file:close()
  return content
end

-- What a theme.toml sets of titlebars and frames, read by default.hypr.workspace-modes.
o.titlebar = {}
o.titlebar_buttons = nil
o.frame = {}

-- Whether a theme's frame shows: with the plugin that draws it, which reloads the
-- config once it is in, and not with gaps turned off, which takes every border away.
function o.frames()
  return hl.plugin.hyprbars and not file_exists(paths.state_home .. "/hexciri/toggles/hypr/window-no-gaps.lua")
end

-- Where nested() reads this process's launch environment, status and cgroup.
''',
     "helpers: theme titlebar/frame state and o.frames()")

edit("default/hypr/hexciri.lua",
     '''-- Current theme overrides.
require_optional.module("hexciri.current.theme.hyprland")

-- Lighter defaults for a session that renders on the CPU, over the theme's.
''',
     '''-- Current theme overrides.
require_optional.module("hexciri.current.theme.hyprland")

-- Titlebars and frames as the theme has them, before the user's own settings.
require("default.hypr.workspace-modes").titlebars()

-- Lighter defaults for a session that renders on the CPU, over the theme's.
''',
     "hexciri.lua: titlebars after theme overrides")

# workspace-modes.lua
edit("default/hypr/workspace-modes.lua",
     '''local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
local TITLEBAR_TAG = "hexciri-titlebar"
local TITLEBAR_HEIGHT = 30
local CASCADE_STEP = 36
''',
     '''local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
local TITLEBAR_TAG = "hexciri-titlebar"
local CASCADE_STEP = 36
''',
     "workspace-modes: titlebar height from plugin config")

edit("default/hypr/workspace-modes.lua",
     '    local titlebar = hl.plugin and hl.plugin.hyprbars and TITLEBAR_HEIGHT or 0\n',
     '    local titlebar = hl.get_config("plugin.hyprbars.bar_height") or 0\n',
     "workspace-modes: place() reads plugin bar_height")

edit("default/hypr/workspace-modes.lua",
     'local function titlebars()\n  if not titlebars_installed() then\n',
     'function M.titlebars()\n  if not titlebars_installed() then\n',
     "workspace-modes: export M.titlebars()")

edit("default/hypr/workspace-modes.lua",
     '''  local colors = theme_colors()
  local window = [[window = "address:%WINDOW%"]]
  local has_app_icon = hl.get_config("plugin.hyprbars.bar_app_icon") ~= nil

  hl.config({
''',
     '''  local colors = theme_colors()
  local window = [[window = "address:%WINDOW%"]]

  hl.config({
''',
     "workspace-modes: drop bar_app_icon probe")

edit("default/hypr/workspace-modes.lua",
     '''        workspace_tag = TITLEBAR_TAG,
        bar_height = TITLEBAR_HEIGHT,
''',
     '''        workspace_tag = TITLEBAR_TAG,
        bar_height = 30,
''',
     "workspace-modes: default bar_height 30")

edit("default/hypr/workspace-modes.lua",
     '''        bar_text_align = "left",
        bar_title_enabled = not has_app_icon,
        -- During an upgrade the loaded plugin can predate this option.
        bar_app_icon = has_app_icon or nil,
        bar_buttons_alignment = "right",
''',
     '''        bar_text_align = "left",
        bar_title_enabled = false,
        bar_app_icon = true,
        bar_buttons_alignment = "right",
''',
     "workspace-modes: app icon on, title off")

edit("default/hypr/workspace-modes.lua",
     '''    },
  })

  hl.window_rule({ match = { class = ".*" }, tag = "+" .. TITLEBAR_TAG })
''',
     '''    },
  })

  hl.config({ plugin = { hyprbars = o.titlebar } })
  hl.config({ plugin = { hyprbars = o.frame } })

  hl.window_rule({ match = { class = ".*" }, tag = "+" .. TITLEBAR_TAG })
''',
     "workspace-modes: apply theme titlebar/frame config")

edit("default/hypr/workspace-modes.lua",
     '''  -- A titlebar over an app's own frame would be a second header, and overlays
  -- meant to sit on top of everything else stay bare.
  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = true })
  -- A game or launcher draws its own frame, and the game tag already names
  -- them, so Hexciri's titlebar stays out of the way of the one they have.
  hl.window_rule({ match = { tag = "game" }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { tag = "pip" }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { class = "^WebcamOverlay-(small|medium|large)$" }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { class = "^Hermes$", title = "^Hermes HUD$" }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { class = "^UnrealEditor$", title = "^$", xwayland = true, float = true }, ["hyprbars:no_bar"] = true })

  -- The titlebars draw each shape themselves, in one frame with one stroke. The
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
end
''',
     '''  -- A titlebar over an app's own frame would be a second header, and overlays
  -- meant to sit on top of everything else stay bare.
  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = true })
  -- A game or launcher draws its own frame, and the game tag already names
  -- them, so Hexciri's titlebar stays out of the way of the one they have.
  for _, overlay in ipairs({
    { tag = "pip" },
    { class = "^WebcamOverlay-(small|medium|large)$" },
    { class = "^Hermes$", title = "^Hermes HUD$" },
  }) do
    hl.window_rule({ match = overlay, ["hyprbars:no_bar"] = true, ["hyprbars:no_frame"] = true })
  end

  -- The titlebars draw each shape themselves, in one frame with one stroke. The
  -- icon shows where there is no such shape, for front and back. A button has
  -- no face of its own: one in the bar's color is a second layer of it, which
  -- shows as a box wherever the window isn't fully opaque.
  local actions = {
    close = { icon = "×", action = "hyprctl dispatch 'hl.dsp.window.close({ " .. window .. " })'" },
    -- Tiling takes the titlebar away, so Super + T is the way back.
    tile = { icon = "◫", action = "hexciri-hyprland-window-tile %WINDOW%" },
    maximize = { icon = "□", action = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \\"maximized\\", action = \\"toggle\\", " .. window .. " })'" },
    front = { icon = "▲", action = "hyprctl dispatch 'hl.dsp.window.alter_zorder({ mode = \\"top\\", " .. window .. " })'" },
    back = { icon = "▼", action = "hyprctl dispatch 'hl.dsp.window.alter_zorder({ mode = \\"bottom\\", " .. window .. " })'" },
    -- Minimized windows wait in the dock, which brings them back.
    minimize = { icon = "−", action = "hexciri-hyprland-window-minimize %WINDOW%" },
  }
  local shown = o.titlebar_buttons or { { action = "close" }, { action = "tile" }, { action = "maximize" }, { action = "minimize" } }
  local text = o.titlebar.col and o.titlebar.col.text or colors.foreground
  for _, button in ipairs(shown) do
    local does = actions[button.action]
    if does then
      hl.plugin.hyprbars.add_button({
        bg_color = "rgba(00000000)",
        fg_color = text,
        size = button.size or 20,
        icon = does.icon,
        shape = button.action,
        action = does.action,
        align = button.side,
        image = button.image,
        image_inactive = button.image_inactive,
        image_hover = button.image_hover,
      })
    end
  end
end
''',
     "workspace-modes: theme buttons and overlay no_frame rules")

edit("default/hypr/workspace-modes.lua",
     '''  if anything_floats() then
    set_up_floating()
  end

  titlebars()
end

-- What floating workspaces need on top of the rest of the config: shadows and
''',
     '''  if anything_floats() then
    set_up_floating()
  end
end

-- What floating workspaces need on top of the rest of the config: shadows and
''',
     "workspace-modes: drop titlebars() from apply()")

print("group D 124-titlebars #25166: %d edits applied" % changed)
