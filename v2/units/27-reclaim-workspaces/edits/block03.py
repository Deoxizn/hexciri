import sys

root = sys.argv[1]
fp = root + "/default/hypr/monitor-workspaces.lua"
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


edit('\n-- Put every workspace whose monitor is plugged in back on it, and every monitor\n',
     '\n-- Hyprland gives keys to the lock surface on the focused monitor. Keep the\n-- shell\'s lock hint and deferred focus across Lua reloads in this instance.\nlocal runtime = os.getenv("XDG_RUNTIME_DIR")\nlocal signature = os.getenv("HYPRLAND_INSTANCE_SIGNATURE")\nlocal lock_focus_file = runtime and signature and runtime .. "/hypr/" .. signature .. "/omarchy-lock-focus"\nlocal lock_focus = lock_focus_file and io.open(lock_focus_file, "r")\nlocal session_locked = lock_focus ~= nil\nlocal deferred_focus = nil\nif lock_focus then\n  deferred_focus = lock_focus:read("l")\n  lock_focus:close()\nend\n\nlocal function save_lock_focus()\n  local file = lock_focus_file and io.open(lock_focus_file, "w")\n  if file then\n    file:write(deferred_focus or "")\n    file:close()\n  end\nend\n\nfunction M.set_session_locked(locked)\n  if session_locked == locked then\n    return\n  end\n\n  session_locked = locked\n  if session_locked then\n    save_lock_focus()\n    return\n  end\n\n  if lock_focus_file then\n    os.remove(lock_focus_file)\n  end\n  local address = deferred_focus\n  deferred_focus = nil\n  if address and hl.get_window("address:" .. address) then\n    hl.dispatch(hl.dsp.focus({ window = "address:" .. address }))\n  end\nend\n\n-- Put every workspace whose monitor is plugged in back on it, and every monitor\n',
     'monitor-workspaces hunk 1')

edit('\n  if changed then\n    if focused_window and hl.get_window("address:" .. focused_window.address) then\n',
     '\n  if changed and session_locked then\n    if focused_window and deferred_focus ~= focused_window.address then\n      deferred_focus = focused_window.address\n      save_lock_focus()\n    end\n    if focused_name and focused_name ~= gone and hl.get_monitor(focused_name) then\n      hl.dispatch(hl.dsp.focus({ monitor = focused_name }))\n    end\n  elseif changed then\n    if focused_window and hl.get_window("address:" .. focused_window.address) then\n',
     'monitor-workspaces hunk 2')

print("monitor focus return: %d edits applied" % changed)

# The lock-focus hint is Hexciri's; no omarchy-named path in the placed tree.
edit('local lock_focus_file = runtime and signature and runtime .. "/hypr/" .. signature .. "/omarchy-lock-focus"',
     'local lock_focus_file = runtime and signature and runtime .. "/hypr/" .. signature .. "/hexciri-lock-focus"',
     "lock focus hint uses the Hexciri name")
