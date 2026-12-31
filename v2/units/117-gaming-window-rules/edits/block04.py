#!/usr/bin/env python3
"""Unit 117 block04: Upstream #26053 — tag Lutris games from LUTRIS_GAME_UUID."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
changed = False

lutris = fork / "default/hypr/apps/lutris.lua"
lutris_content = '''-- Lutris sets LUTRIS_GAME_UUID on every game it starts. umu and GE-Proton often
-- leave the window class as the exe name, and those windows float, so the
-- steam_proton rule misses them and steam.lua leaves floating windows alone.
-- A controller never resets the idle timer, so an untagged game still starts
-- the screensaver. Walk the window's process and its parents: gamescope and
-- pressure-vessel children often do not carry the variable themselves.
-- A game launched from Lutris through Steam does not inherit the variable;
-- that window is tagged from its steam_app_<id> class instead.

local function process_has_lutris_game(pid)
  local file = pid and pid > 0 and io.open("/proc/" .. tostring(pid) .. "/environ", "rb")
  if not file then
    return false
  end
  local env = "\\0" .. (file:read("*a") or "")
  file:close()
  return env:match("%zLUTRIS_GAME_UUID=([^%z]+)") ~= nil
end

local function parent_pid(pid)
  local status = io.open("/proc/" .. tostring(pid) .. "/status", "r")
  if not status then
    return nil
  end
  local text = status:read("*a") or ""
  status:close()
  return tonumber(text:match("PPid:%s+(%d+)"))
end

local function launched_from_lutris(pid)
  local seen = 0
  while pid and pid > 1 and seen < 16 do
    if process_has_lutris_game(pid) then
      return true
    end
    local next_pid = parent_pid(pid)
    if not next_pid or next_pid == pid then
      return false
    end
    pid = next_pid
    seen = seen + 1
  end
  return false
end

local function tag_lutris_game(window)
  if window == nil or o.has_tag(window, "game") then
    return
  end
  -- A browser or terminal started from a game inherits the variable.
  if o.has_tag(window, "chromium-based-browser") or o.has_tag(window, "firefox-based-browser") or o.has_tag(window, "terminal") then
    return
  end
  if not launched_from_lutris(window.pid) then
    return
  end
  hl.dispatch(hl.dsp.window.tag({ tag = "+game", window = window }))
end

hl.on("window.open", tag_lutris_game)

for _, window in ipairs(hl.get_windows()) do
  tag_lutris_game(window)
end
'''

if not lutris.exists() or lutris.read_text(encoding="utf-8") != lutris_content:
    lutris.parent.mkdir(parents=True, exist_ok=True)
    lutris.write_text(lutris_content, encoding="utf-8")
    print("patched: default/hypr/apps/lutris.lua (#26053)")
    changed = True
else:
    print("default/hypr/apps/lutris.lua: already patched (#26053), skipping")

games = fork / "default/hypr/apps/games.lua"
graw = games.read_text(encoding="utf-8")
comment_sentinel = "LUTRIS_GAME_UUID in lutris.lua."
if comment_sentinel not in graw:
    old = "-- and steam_proton when another launcher (Epic, Heroic, Lutris) runs it.\n"
    new = (
        "-- and steam_proton when another launcher (Epic, Heroic, Lutris) runs it.\n"
        "-- A Lutris game whose window keeps the exe name is tagged from\n"
        "-- LUTRIS_GAME_UUID in lutris.lua.\n"
    )
    if graw.count(old) != 1:
        raise SystemExit(f"apps/games.lua: expected 1 match for anchor, got {graw.count(old)}")
    games.write_text(graw.replace(old, new, 1), encoding="utf-8")
    print("patched: default/hypr/apps/games.lua (#26053)")
    changed = True
else:
    print("default/hypr/apps/games.lua: already patched (#26053), skipping")

if not changed:
    print("unit 117 block04: no changes")
