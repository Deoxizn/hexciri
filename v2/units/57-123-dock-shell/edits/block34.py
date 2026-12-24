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


edit('default/hypr/glass.lua',
     '        size = 4,\n        passes = 2,\n        new_optimizations = true,\n        xray = false,\n        contrast = 1.0,\n        brightness = 0.75,\n        noise = 0.01,\n',
     '        size = 4,\n        passes = 2,\n        new_optimizations = true,\n        -- Floating windows otherwise recompute live blur every frame. Cached\n        -- blur samples the wallpaper, which is the same trade tiled windows\n        -- already make.\n        xray = true,\n        contrast = 1.0,\n        brightness = 0.75,\n        noise = 0.01,\n',
     'default/hypr/glass.lua hunk 1')

edit('default/hypr/toggles/bar-glassy.lua',
     '  match = { namespace = "^hexciri-bar$" },\n  blur = true,\n  ignore_alpha = 0.3,\n})\n',
     '  match = { namespace = "^hexciri-bar$" },\n  blur = true,\n  ignore_alpha = 0.3,\n  -- Hyprland skips the cached blur path unless the layer itself asks for xray.\n  xray = true,\n})\n',
     'default/hypr/toggles/bar-glassy.lua hunk 2')

edit('default/hypr/toggles/dock-glassy.lua',
     '  match = { namespace = "^hexciri-dock$" },\n  blur = true,\n  ignore_alpha = 0.3,\n})\n',
     '  match = { namespace = "^hexciri-dock$" },\n  blur = true,\n  ignore_alpha = 0.3,\n  -- Hyprland skips the cached blur path unless the layer itself asks for xray.\n  xray = true,\n})\n',
     'default/hypr/toggles/dock-glassy.lua hunk 3')

edit('default/hypr/toggles/window-glassy.lua',
     '  blur = true,\n  ignore_alpha = 0.3,\n})\n',
     '  blur = true,\n  ignore_alpha = 0.3,\n})\n\n-- The bar, dock and notification layers stay mapped, so live blur behind them\n-- runs on every frame. Transient layers keep live blur.\nhl.layer_rule({\n  match = { namespace = "^hexciri-(bar|dock|notifications)$" },\n  xray = true,\n})\n',
     'default/hypr/toggles/window-glassy.lua hunk 4')

print("23844: %d edits applied" % changed)
