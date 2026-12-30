import sys

root = sys.argv[1]
fp = root + "/default/hypr/workspace-modes.lua"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# PR #25251: keep a window tiled by hand on a floating workspace through a reload.
MARKER = "-- Loading the config arranges windows that are already in place."
if MARKER in s:
    print("workspace-modes arrange_loaded: already present, skipping")
else:
    old1 = "  float_for_mode(floating)\nend\n"
    new1 = ("  float_for_mode(floating)\n"
            "end\n"
            "\n"
            "-- Loading the config arranges windows that are already in place. One the mode\n"
            "-- has arranged before that is tiled now was tiled by the user, and stays so.\n"
            "local function arrange_loaded(windows)\n"
            "  local waiting = {}\n"
            "\n"
            "  for _, window in ipairs(windows) do\n"
            "    local tiled_by_hand = not window.floating and o.has_tag(window, WORKSPACE_TAG)\n"
            "      and floating_workspace(window.workspace and window.workspace.id)\n"
            "\n"
            "    if not tiled_by_hand then\n"
            "      table.insert(waiting, window)\n"
            "    end\n"
            "  end\n"
            "\n"
            "  arrange(waiting)\n"
            "end\n")
    if old1 in s:
        s = s.replace(old1, new1, 1)
        print("patched: workspace-modes adds arrange_loaded (#25251)")
    else:
        sys.exit("ERROR: workspace-modes arrange anchor not found")

old2 = "  arrange(hl.get_workspace_windows(workspace))\n"
new2 = "  arrange_loaded(hl.get_workspace_windows(workspace))\n"
if old2 in s:
    s = s.replace(old2, new2, 1)
    print("patched: workspace-modes uses arrange_loaded on workspace mode change")
elif new2 in s:
    print("workspace-modes arrange_loaded call: already present, skipping")
else:
    sys.exit("ERROR: workspace-modes arrange call anchor not found")

old3 = "    arrange(hl.get_windows())\n"
new3 = "    arrange_loaded(hl.get_windows())\n"
if old3 in s:
    s = s.replace(old3, new3, 1)
    print("patched: workspace-modes uses arrange_loaded on apply")
elif new3 in s:
    print("workspace-modes arrange_loaded apply: already present, skipping")
else:
    sys.exit("ERROR: workspace-modes arrange apply anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
