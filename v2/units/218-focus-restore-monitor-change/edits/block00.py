import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


# Port of upstream PR #24335: restore focus after a monitor change without
# crashing Hyprland.
old = """  elseif changed then
    if focused_window and hl.get_window("address:" .. focused_window.address) then
      hl.dispatch(hl.dsp.focus({ window = "address:" .. focused_window.address }))
    elseif focused_name and focused_name ~= gone and hl.get_monitor(focused_name) then
      hl.dispatch(hl.dsp.focus({ monitor = focused_name }))
    end
  end"""
new = """  elseif changed then
    local window = focused_window and hl.get_window("address:" .. focused_window.address)
    local workspace = window and window.workspace

    if workspace and workspace.visible then
      hl.dispatch(hl.dsp.focus({ window = "address:" .. focused_window.address }))
    elseif regular(workspace) then
      -- Focusing a window on a hidden workspace switches the window's old monitor
      -- to it, which crashes Hyprland once that monitor is gone; this uses the new one.
      hl.dispatch(hl.dsp.focus({ workspace = tostring(workspace.id) }))
    elseif not window and focused_name and focused_name ~= gone and hl.get_monitor(focused_name) then
      hl.dispatch(hl.dsp.focus({ monitor = focused_name }))
    end
  end"""
edit("default/hypr/monitor-workspaces.lua", old, new, "monitor-workspaces focus restore (PR #24335)")

print("focus-restore: %d edits applied" % changed)
