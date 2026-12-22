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


edit('default/hypr/workspace-modes.lua',
     'local set_up_floating\nlocal cascade = 0\nlocal open_rules = 0\n\nlocal function set_floating(window, floating)\n  hl.dispatch(hl.dsp.window.float({ action = floating and "on" or "off", window = window }))\n',
     'local set_up_floating\nlocal cascade = 0\nlocal open_rules = 0\n-- Workspace changes that must wait for a window to leave fullscreen.\nlocal pending_float = {}\n\nlocal function set_floating(window, floating)\n  hl.dispatch(hl.dsp.window.float({ action = floating and "on" or "off", window = window }))\n',
     'default/hypr/workspace-modes.lua hunk 1')

edit('default/hypr/workspace-modes.lua',
     '\n  for _, window in ipairs(windows) do\n    set_on_floating_workspace(window, true)\n\n    if not window.floating and (window.fullscreen or 0) == 0 then\n      set_claimed(window, true)\n      table.insert(claiming, {\n        window = window,\n        spot = { x = window.at.x, y = window.at.y, width = window.size.x, height = window.size.y },\n      })\n    end\n  end\n\n',
     '\n  for _, window in ipairs(windows) do\n    set_on_floating_workspace(window, true)\n    if not window.floating then\n      if (window.fullscreen or 0) == 0 then\n        set_claimed(window, true)\n        table.insert(claiming, {\n          window = window,\n          spot = { x = window.at.x, y = window.at.y, width = window.size.x, height = window.size.y },\n        })\n      elseif window.address then\n        pending_float[window.address] = true\n      end\n    end\n  end\n\n',
     'default/hypr/workspace-modes.lua hunk 2')

edit('default/hypr/workspace-modes.lua',
     '  local mine = claimed()\n\n  for _, window in ipairs(windows) do\n    local id = tonumber(workspace and workspace.id or (window.workspace and window.workspace.id))\n\n    if id and id >= 1 then\n',
     '  local mine = claimed()\n\n  for _, window in ipairs(windows) do\n    if window.address then\n      pending_float[window.address] = nil\n    end\n\n    local id = tonumber(workspace and workspace.id or (window.workspace and window.workspace.id))\n\n    if id and id >= 1 then\n',
     'default/hypr/workspace-modes.lua hunk 3')

edit('default/hypr/workspace-modes.lua',
     "    claim_opened(window)\n    unmaximize_others(window)\n    arrange({ window })\n  end)\n\n  -- A move is still being committed when this fires, and changing the window's\n",
     '    claim_opened(window)\n    unmaximize_others(window)\n    arrange({ window })\n  end)\n\n  hl.on("window.close", function(window)\n    if window.address then\n      pending_float[window.address] = nil\n    end\n  end)\n\n  -- A move is still being committed when this fires, and changing the window\'s\n',
     'default/hypr/workspace-modes.lua hunk 4')

edit('default/hypr/workspace-modes.lua',
     '    end, { type = "oneshot", timeout = 1 })\n  end)\n\n  -- A fullscreen window is left as it is, so it is arranged once it comes back\n  -- out: a tiled one leaving fullscreen on a floating workspace floats then.\n  hl.on("window.fullscreen", function(window)\n    hl.timer(function()\n      arrange({ window })\n    end, { type = "oneshot", timeout = 1 })\n  end)\n\n',
     '    end, { type = "oneshot", timeout = 1 })\n  end)\n\n  -- Wait until both fullscreen and maximized modes are off before completing\n  -- a pending float. Windows tiled by hand have no pending change.\n  hl.on("window.fullscreen", function(window)\n    hl.timer(function()\n      if (window.fullscreen or 0) == 0 and (pending_float[window.address] or window.floating) then\n        arrange({ window })\n      end\n    end, { type = "oneshot", timeout = 1 })\n  end)\n\n',
     'default/hypr/workspace-modes.lua hunk 5')

print("23980: %d edits applied" % changed)
