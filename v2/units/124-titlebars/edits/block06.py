import sys

root = sys.argv[1]
fp = root + "/default/hypr/workspace-modes.lua"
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


edit('''-- Hyprland has dwindle and scrolling as tiled layouts, but nothing that floats a
-- whole workspace: it reports a workspace's `tiledLayout` and takes an unknown
-- layout name in silence, falling back to dwindle. So floating is applied to the
-- windows themselves.
''',
     '''-- Hyprland has dwindle, monocle, and scrolling as tiled layouts, but nothing
-- that floats a whole workspace: it reports a workspace's `tiledLayout` and
-- takes an unknown layout name in silence, falling back to dwindle. So
-- floating is applied to the windows themselves.
''',
     'workspace-modes: comment names monocle')

print("workspace-modes comment: %d edits applied" % changed)
