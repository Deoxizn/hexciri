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


# Upstream #23430: Hyprland renumbers a workspace without revisiting its mode,
# so a window carried onto a floating workspace stayed tiled. Re-apply the
# mode saved for the id it landed on.
edit("default/hypr/monitor-workspaces.lua",
     """  if merged[old] or merged[id] then
    merged[id] = merged[old]
    merged[old] = nil
    save_merged()
  end
end
""",
     """  if merged[old] or merged[id] then
    merged[id] = merged[old]
    merged[old] = nil
    save_merged()
  end

  -- Hyprland renumbers the workspace without revisiting its mode; apply the
  -- mode saved for the id it landed on.
  if o.workspace_renumbered then
    o.workspace_renumbered(id)
  end
end
""",
     "monitor-workspaces calls back after a renumber")

edit("default/hypr/workspace-modes.lua",
     """  arrange(hl.get_workspace_windows(workspace))
  sync_open_rules()
  update_input()
end

local function theme_colors()
""",
     """  arrange(hl.get_workspace_windows(workspace))
  sync_open_rules()
  update_input()
end

-- A workspace moved to another number takes the mode of the number it lands
-- on: tiled windows carried onto a floating workspace are floated and tagged,
-- and floating ones carried onto a tiled workspace are tiled again.
function o.workspace_renumbered(id)
  if anything_floats() then
    watch()
    set_up_floating()
  end

  if watching then
    arrange(hl.get_workspace_windows(tostring(id)), hl.get_workspace(id))
  end
end

local function theme_colors()
""",
     "workspace-modes applies the landed-on mode")

print("workspace renumber mode: %d edits applied" % changed)
