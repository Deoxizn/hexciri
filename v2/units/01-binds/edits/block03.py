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


edit('default/hypr/apps/terminals.lua',
     ')\n',
     ')\n\n-- Apps whose embedded terminal shares a window with editor or chat fields.\n-- Zed\'s Linux keymap binds Ctrl+Insert and Shift+Insert in the editor, project\n-- panel, and terminal, and its Wayland app IDs come from\n-- ReleaseChannel::app_id. T3 Code accepts them in its terminal and chat. Add\n-- other verified classes with o.window("<class>", { tag = "+embedded-terminal" }).\no.window(\n  "^(dev\\\\.zed\\\\.Zed(-(Dev|Nightly|Preview))?|com\\\\.t3tools\\\\.T3Code)$",\n  { tag = "+embedded-terminal" }\n)\n',
     'default/hypr/apps/terminals.lua hunk 1')

edit('default/hypr/bindings/clipboard.lua',
     '\n-- Lean on the terminal tag from default/hypr/apps/terminals.lua so there\'s one\n-- definition of what counts as a terminal. Dynamic tags carry a trailing "*".\nlocal function active_window_is_terminal()\n  local window = hl.get_active_window()\n  if not window then\n    return false\n  end\n\n  for _, tag in ipairs(window.tags or {}) do\n    if tag:gsub("%*$", "") == "terminal" then\n      return true\n    end\n  end\n\n  return false\nend\n\nlocal function universal_clipboard_shortcut(default_mods, default_key, terminal_mods, terminal_key)\n  return function()\n    if active_window_is_terminal() then\n      send_shortcut_once(terminal_mods, terminal_key)()\n    else\n',
     '\nlocal function universal_clipboard_shortcut(default_mods, default_key, terminal_mods, terminal_key, embedded_mods, embedded_key)\n  return function()\n    local window = hl.get_active_window()\n    if window and o.has_tag(window, "terminal") then\n      send_shortcut_once(terminal_mods, terminal_key)()\n    elseif window and o.has_tag(window, "embedded-terminal") then\n      send_shortcut_once(embedded_mods, embedded_key)()\n    else\n',
     'default/hypr/bindings/clipboard.lua hunk 2')

edit('default/hypr/bindings/clipboard.lua',
     'o.bind("SUPER + A", "Select all", send_shortcut_once("CTRL", "A"))\no.bind("SUPER + C", "Universal copy", universal_clipboard_shortcut("CTRL", "C", "CTRL SHIFT", "C"))\n-- Scripts paste the same way with `hyprctl dispatch \'o.universal_paste\'`.\no.universal_paste = universal_clipboard_shortcut("CTRL", "V", "CTRL SHIFT", "V")\no.bind("SUPER + V", "Universal paste", o.universal_paste)\n',
     'o.bind("SUPER + A", "Select all", send_shortcut_once("CTRL", "A"))\no.bind("SUPER + C", "Universal copy", universal_clipboard_shortcut("CTRL", "C", "CTRL SHIFT", "C", "CTRL", "Insert"))\n-- Scripts paste the same way with `hyprctl dispatch \'o.universal_paste\'`.\no.universal_paste = universal_clipboard_shortcut("CTRL", "V", "CTRL SHIFT", "V", "SHIFT", "Insert")\no.bind("SUPER + V", "Universal paste", o.universal_paste)\n',
     'default/hypr/bindings/clipboard.lua hunk 3')

print("terminal chords: %d edits applied" % changed)
