#!/usr/bin/env python3
"""Unit 217 block01: Upstream #26052 + #25935 — monitor port replacement reload and pin saved positions."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "default/hypr/monitor-settings.lua"
raw = p.read_text(encoding="utf-8")

sentinel_26052 = "local function reload_if_replaced(settings, identities)"
sentinel_25935 = "local positioned = {}"

if sentinel_26052 in raw and sentinel_25935 in raw:
    print("default/hypr/monitor-settings.lua: already patched (#26052, #25935), skipping")
    sys.exit(0)

if sentinel_25935 not in raw:
    old_matches = (
        "-- Whether a monitor already runs at its saved mode, position and scale.\n"
        "local function matches(monitor, saved)\n"
    )
    new_matches = (
        "-- An auto-placed monitor can sit at its saved coordinates until the next\n"
        "-- output arrives. Trust them only once we've set the connector's position.\n"
        "local positioned = {}\n\n"
        "local function matches(monitor, saved)\n"
    )
    if raw.count(old_matches) != 1:
        raise SystemExit(f"monitor-settings.lua: expected 1 match for matches anchor, got {raw.count(old_matches)}")
    raw = raw.replace(old_matches, new_matches, 1)

    old_pos = "    if tonumber(x) ~= monitor.x or tonumber(y) ~= monitor.y then\n"
    new_pos = "    if positioned[monitor.name] ~= saved.position or tonumber(x) ~= monitor.x or tonumber(y) ~= monitor.y then\n"
    if raw.count(old_pos) != 1:
        raise SystemExit(f"monitor-settings.lua: expected 1 match for position anchor, got {raw.count(old_pos)}")
    raw = raw.replace(old_pos, new_pos, 1)

    old_apply_line = "      hl.monitor(rule(monitor.name, saved))\n"
    new_apply_line = (
        "      hl.monitor(rule(monitor.name, saved))\n"
        "      positioned[monitor.name] = saved.position\n"
    )
    if raw.count(old_apply_line) != 1:
        raise SystemExit(f"monitor-settings.lua: expected 1 match for hl.monitor anchor, got {raw.count(old_apply_line)}")
    raw = raw.replace(old_apply_line, new_apply_line, 1)

    if 'hl.on("monitor.removed"' not in raw:
        old_added = (
            'hl.on("monitor.added", function(monitor)\n'
            '  M.apply(false, monitor and monitor.name)\n'
            'end)\n'
        )
        new_added = old_added + (
            '\n-- The removed monitor is still listed during teardown; read the remaining\n'
            '-- monitors once teardown has returned, without applying any monitor rules.\n'
            'hl.on("monitor.removed", function(monitor)\n'
            '  if monitor and monitor.name then\n'
            '    positioned[monitor.name] = nil\n'
            '  end\n'
            '  hl.timer(M.update_gdk_scale, { type = "oneshot", timeout = 1 })\n'
            'end)\n'
        )
        if raw.count(old_added) != 1:
            raise SystemExit(f"monitor-settings.lua: expected 1 match for monitor.added anchor, got {raw.count(old_added)}")
        raw = raw.replace(old_added, new_added, 1)

if sentinel_26052 not in raw:
    old_gdk_anchor = "-- GDK_SCALE is one value for the whole session"
    reload_helper = (
        "-- Port -> the monitor last seen on it, since the config loaded.\n"
        "local on_port = {}\n"
        "local reloading = false\n\n"
        "-- Hyprland keeps a port's rule until a reload. One reload clears every\n"
        "-- replaced monitor's rule and starts this file over.\n"
        "local function reload_if_replaced(settings, identities)\n"
        "  if reloading then return end\n\n"
        "  for name, identity in pairs(identities) do\n"
        "    local previous = on_port[name]\n"
        "    if identity ~= name and previous ~= identity and settings[previous] then\n"
        "      reloading = true\n"
        '      hl.exec_cmd("hexciri-hyprland-reload-guard paused || hexciri-restart-hyprctl")\n'
        "      return\n"
        "    end\n\n"
        "    -- A missing description can be temporary. Keep the saved owner unless\n"
        "    -- the anonymous monitor has a rule of its own under the port name.\n"
        "    if identity ~= name or not settings[previous] or settings[name] then\n"
        "      on_port[name] = identity\n"
        "    end\n"
        "  end\n"
        "end\n\n"
    )
    if raw.count(old_gdk_anchor) != 1:
        raise SystemExit(f"monitor-settings.lua: expected 1 match for GDK_SCALE comment, got {raw.count(old_gdk_anchor)}")
    raw = raw.replace(old_gdk_anchor, reload_helper + old_gdk_anchor, 1)

    old_apply_tail = (
        "  set_gdk_scale(settings, identities)\n"
        "end\n\n"
        "-- Bring GDK_SCALE up to date after a save"
    )
    new_apply_tail = (
        "  set_gdk_scale(settings, identities)\n"
        "  reload_if_replaced(settings, identities)\n"
        "end\n\n"
        "-- Bring GDK_SCALE up to date after a save"
    )
    if raw.count(old_apply_tail) != 1:
        raise SystemExit(f"monitor-settings.lua: expected 1 match for apply tail, got {raw.count(old_apply_tail)}")
    raw = raw.replace(old_apply_tail, new_apply_tail, 1)

p.write_text(raw, encoding="utf-8")
print("patched: default/hypr/monitor-settings.lua (#26052, #25935)")
