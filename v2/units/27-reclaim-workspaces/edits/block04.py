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


edit('default/hypr/monitor-workspaces.lua',
     '-- Connector -> identity for the monitors plugged in now.\nlocal current = {}\n\nlocal function load_blocks()\n  local file = io.open(STATE_FILE, "r")\n  if not file then\n',
     '-- Connector -> identity for the monitors plugged in now.\nlocal current = {}\n\n-- Connector -> callback for the latest deferred removal.\nlocal pending_removals = {}\n\nlocal function clear_pending_removal(name)\n  if name then\n    pending_removals[name] = nil\n  end\nend\n\nlocal function load_blocks()\n  local file = io.open(STATE_FILE, "r")\n  if not file then\n',
     'default/hypr/monitor-workspaces.lua hunk 1')

edit('default/hypr/monitor-workspaces.lua',
     'end)\n\nhl.on("monitor.added", function(monitor)\n  M.reconcile(monitor and monitor.name)\nend)\n\n-- Hyprland reports the removal from inside the monitor\'s teardown, where moving\n',
     'end)\n\nhl.on("monitor.added", function(monitor)\n  local name = monitor and monitor.name\n  clear_pending_removal(name)\n  M.reconcile(name)\nend)\n\n-- Hyprland reports the removal from inside the monitor\'s teardown, where moving\n',
     'default/hypr/monitor-workspaces.lua hunk 2')

edit('default/hypr/monitor-workspaces.lua',
     '-- reconcile once the teardown has returned.\nhl.on("monitor.removed", function(monitor)\n  local name = monitor and monitor.name\n  hl.timer(function()\n    M.reconcile(nil, name)\n  end, { type = "oneshot", timeout = 1 })\nend)\n\no.workspaces = M\n',
     '-- reconcile once the teardown has returned.\nhl.on("monitor.removed", function(monitor)\n  local name = monitor and monitor.name\n  if not name then\n    return\n  end\n\n  local function reconcile_removal()\n    if pending_removals[name] ~= reconcile_removal then\n      return\n    end\n    pending_removals[name] = nil\n    M.reconcile(nil, name)\n  end\n\n  pending_removals[name] = reconcile_removal\n  hl.timer(reconcile_removal, { type = "oneshot", timeout = 1 })\nend)\n\no.workspaces = M\n',
     'default/hypr/monitor-workspaces.lua hunk 3')

print("Group C 27-reclaim-workspaces: %d edits applied" % changed)
