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


edit('default/hypr/bindings/utilities.lua',
     '  )\nend\n\no.bind("SUPER + CTRL + Z", "Zoom in", function()\n  local zoom = hl.get_config("cursor.zoom_factor") or 1\n  hl.config({ cursor = { zoom_factor = zoom + 1 } })\nend)\n\no.bind("SUPER + CTRL + ALT + Z", "Reset zoom", function()\n  hl.config({ cursor = { zoom_factor = 1 } })\nend)\n\no.bind("SUPER + CTRL + L", "Lock system", "hexciri-system-lock")\n',
     '  )\nend\n\nlocal zoom_env = "OMARCHY_CURSOR_ZOOM"\n\nlocal function set_zoom(zoom)\n  hl.config({ cursor = { zoom_factor = zoom } })\nend\n\n-- A reload replaces the Lua state, but the compositor keeps its environment.\nhl.on("config.reloaded", function()\n  local zoom = tonumber(os.getenv(zoom_env))\n  if zoom and zoom > 1 then\n    set_zoom(zoom)\n  end\nend)\n\no.bind("SUPER + CTRL + Z", "Zoom in", function()\n  local zoom = (hl.get_config("cursor.zoom_factor") or 1) + 1\n  hl.env(zoom_env, tostring(zoom))\n  set_zoom(zoom)\nend)\n\no.bind("SUPER + CTRL + ALT + Z", "Reset zoom", function()\n  hl.env(zoom_env, "")\n  set_zoom(1)\nend)\n\no.bind("SUPER + CTRL + L", "Lock system", "hexciri-system-lock")\n',
     'default/hypr/bindings/utilities.lua hunk 1')

print("23666: %d edits applied" % changed)
