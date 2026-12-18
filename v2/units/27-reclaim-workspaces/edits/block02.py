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


# Upstream #23475: Hyprland can leave occupied workspaces without a monitor
# after a teardown; move them to a surviving display, keeping their numbers.
edit("""  restore()

  -- Views first for a new monitor""",
     """  -- Hyprland can leave occupied workspaces without a monitor after teardown.
  local function rehome()
    local fallback
    for _, monitor in ipairs(monitors) do
      if monitor.name ~= "FALLBACK" then
        fallback = monitor
        break
      end
    end
    if not fallback then
      return
    end

    for _, workspace in ipairs(hl.get_workspaces()) do
      if regular(workspace) and not workspace.monitor and (workspace.windows or 0) > 0 then
        local target = owner(workspace.id, monitors, by_connector)
        if not target or target.name == "FALLBACK" then
          target = fallback
        end
        hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(workspace.id), monitor = target.name }))
        changed = true
      end
    end
  end

  restore()

  -- Views first for a new monitor""",
     "rehome occupied monitorless workspaces")

edit("""  place()
  merge()

  -- Moving a visible workspace home leaves a gap Hyprland fills with anything.""",
     """  place()
  merge()
  -- Recover orphaned workspaces without renumbering them on this pass.
  rehome()

  -- Moving a visible workspace home leaves a gap Hyprland fills with anything.""",
     "run rehome after merge")

print("monitorless workspace reclaim: %d edits applied" % changed)
