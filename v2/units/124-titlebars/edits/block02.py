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


# Upstream #23200: more apps frame themselves, and a game or launcher keeps its
# own frame because the game tag already names it.
edit("default/hypr/helpers.lua",
     'o.self_framed_apps = "(" .. o.chromium_browsers .. "|org\\\\.gnome\\\\.(DiskUtility|Papers))"\n',
     'o.self_framed_apps = "(" .. o.chromium_browsers .. "|org\\\\.gnome\\\\.(DiskUtility|Papers)|steam|discord|vesktop|spotify|obsidian|md\\\\.obsidian\\\\.Obsidian)"\n',
     "helpers names more self-framed apps")

edit("default/hypr/workspace-modes.lua",
     '  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = true })\n',
     '  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = true })\n  -- A game or launcher draws its own frame, and the game tag already names\n  -- them, so Hexciri\'s titlebar stays out of the way of the one they have.\n  hl.window_rule({ match = { tag = "game" }, ["hyprbars:no_bar"] = true })\n',
     "titlebars stay off game windows")

print("self-framed apps: %d edits applied" % changed)
