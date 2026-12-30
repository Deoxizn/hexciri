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


edit('default/hypr/workspace-modes.lua',
     '  hl.window_rule({ match = { tag = "game" }, ["hyprbars:no_bar"] = true })\n  hl.window_rule({ match = { tag = "pip" }, ["hyprbars:no_bar"] = true })\n  hl.window_rule({ match = { class = "^WebcamOverlay-(small|medium|large)$" }, ["hyprbars:no_bar"] = true })\n  hl.window_rule({ match = { class = "^Hermes$", title = "^Hermes HUD$" }, ["hyprbars:no_bar"] = true })\n\n  -- The titlebars draw each shape themselves, in one frame with one stroke. The\n  -- icon is the text a plugin from before the shapes shows in its place. A\n',
     '  hl.window_rule({ match = { tag = "game" }, ["hyprbars:no_bar"] = true })\n  hl.window_rule({ match = { tag = "pip" }, ["hyprbars:no_bar"] = true })\n  hl.window_rule({ match = { class = "^WebcamOverlay-(small|medium|large)$" }, ["hyprbars:no_bar"] = true })\n  hl.window_rule({ match = { class = "^Hermes$", title = "^Hermes HUD$" }, ["hyprbars:no_bar"] = true })\n  hl.window_rule({ match = { class = "^UnrealEditor$", title = "^$", xwayland = true, float = true }, ["hyprbars:no_bar"] = true })\n\n  -- The titlebars draw each shape themselves, in one frame with one stroke. The\n  -- icon is the text a plugin from before the shapes shows in its place. A\n',
     'default/hypr/workspace-modes.lua hunk 1')

print("group D 124-titlebars: %d edits applied" % changed)
