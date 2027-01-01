#!/usr/bin/env python3
"""Unit 117 block05: Upstream #26237 — restore Steam Big Picture fullscreen when a game closes."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "default/hypr/apps/steam.lua"
raw = p.read_text(encoding="utf-8")
sentinel = "local displaced = {}"
if sentinel in raw:
    print("default/hypr/apps/steam.lua: already patched (#26237), skipping")
    raise SystemExit(0)

old = 'hl.on("window.open", function(window)'
new = '''-- A tiled game can displace Big Picture before window.open runs.
-- Remember the fullscreen Steam client while the workspace still has it.
local displaced = {}

hl.on("window.open_early", function(window)
  local workspace = window.workspace
  local client = workspace and workspace.fullscreen_window
  if client and client.class == "steam" and client.fullscreen == 2 then
    displaced[window.address] = { address = client.address, workspace = workspace.id }
  end
end)

-- A launcher or dialog can share the game's class without ever taking fullscreen.
hl.on("window.fullscreen", function(window)
  local client = displaced[window.address]
  if client and window.fullscreen == 2 then client.taken = true end
end)

hl.on("window.close", function(window)
  local client = displaced[window.address]
  if not client then return end
  displaced[window.address] = nil
  if not client.taken then return end
  if not (window.class or ""):match("^steam_app_%d+$") and not o.has_tag(window, "steam-game") then return end

  -- Let Hyprland finish transferring focus. Never pull the user back
  -- from another window or workspace.
  hl.timer(function()
    local active = hl.get_active_window()
    if active and active.address == client.address and active.class == "steam"
      and active.workspace and active.workspace.id == client.workspace and active.fullscreen == 0 then
      hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = active }))
    end
  end, { type = "oneshot", timeout = 1 })
end)

hl.on("window.open", function(window)'''
if raw.count(old) != 1:
    raise SystemExit(f"default/hypr/apps/steam.lua: expected 1 match, got {raw.count(old)}")
p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: default/hypr/apps/steam.lua (#26237)")
