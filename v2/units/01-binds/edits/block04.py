import sys

root = sys.argv[1]
fp = root + "/default/hypr/bindings/clipboard.lua"
changed = 0


def edit(old, new, label):
    global changed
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


edit('\nlocal function universal_clipboard_shortcut(default_mods, default_key, terminal_mods, terminal_key, embedded_mods, embedded_key)\n  return function()\n',
     '\nlocal cursor_clipboard_marker = require("default.hypr.paths").state_home .. "/hexciri/cursor-clipboard"\n\nlocal function cursor_clipboard_enabled(window)\n  local marker = io.open(cursor_clipboard_marker, "r")\n  if marker then\n    marker:close()\n  else\n    return false\n  end\n\n  -- A separate profile or extension directory does not share the installation.\n  local process = window.pid and io.open("/proc/" .. window.pid .. "/cmdline", "rb")\n  if not process then\n    return false\n  end\n\n  local command_line = process:read("*a")\n  process:close()\n  for arg in command_line:gmatch("[^%z]+") do\n    local flag = arg:match("^[^=]+")\n    if flag == "--disable-extensions" or flag == "--disable-extension"\n        or flag == "--profile" or flag == "--user-data-dir" or flag == "--extensions-dir" then\n      return false\n    end\n  end\n  return command_line ~= ""\nend\n\nlocal function universal_clipboard_shortcut(default_mods, default_key, terminal_mods, terminal_key, insert_mods)\n  local insert = send_shortcut_once(insert_mods, "Insert")\n  return function()\n',
     'clipboard cursor merge hunk 1')

edit('    elseif window and o.has_tag(window, "embedded-terminal") then\n      send_shortcut_once(embedded_mods, embedded_key)()\n    else\n',
     '    elseif window and o.has_tag(window, "embedded-terminal") then\n      insert()\n    elseif window and window.class == "cursor" and cursor_clipboard_enabled(window) then\n      insert()\n    else\n',
     'clipboard cursor merge hunk 2')

edit('o.bind("SUPER + A", "Select all", send_shortcut_once("CTRL", "A"))\no.bind("SUPER + C", "Universal copy", universal_clipboard_shortcut("CTRL", "C", "CTRL SHIFT", "C", "CTRL", "Insert"))\n-- Scripts paste the same way with `hyprctl dispatch \'o.universal_paste\'`.\no.universal_paste = universal_clipboard_shortcut("CTRL", "V", "CTRL SHIFT", "V", "SHIFT", "Insert")\no.bind("SUPER + V", "Universal paste", o.universal_paste)\n',
     'o.bind("SUPER + A", "Select all", send_shortcut_once("CTRL", "A"))\no.bind("SUPER + C", "Universal copy", universal_clipboard_shortcut("CTRL", "C", "CTRL SHIFT", "C", "CTRL"))\n-- Scripts paste the same way with `hyprctl dispatch \'o.universal_paste\'`.\no.universal_paste = universal_clipboard_shortcut("CTRL", "V", "CTRL SHIFT", "V", "SHIFT")\no.bind("SUPER + V", "Universal paste", o.universal_paste)\n',
     'clipboard cursor merge hunk 3')

print("cursor clipboard merge: %d edits applied" % changed)
