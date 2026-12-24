import sys

root = sys.argv[1]
fp = root + "/default/hexciri/hexciri-menu.jsonc"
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


edit('  "appearance.workspace-layout.dwindle": {"icon":"󱓻","label":"Tiling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"dwindle\\" ]]","action":"hexciri-hyprland-workspace-layout-default dwindle"},\n  "appearance.workspace-layout.floating":',
     '  "appearance.workspace-layout.dwindle": {"icon":"󱓻","label":"Tiling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"dwindle\\" ]]","action":"hexciri-hyprland-workspace-layout-default dwindle"},\n  "appearance.workspace-layout.monocle": {"icon":"□","label":"Monocle","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"monocle\\" ]]","action":"hexciri-hyprland-workspace-layout-default monocle"},\n  "appearance.workspace-layout.floating":',
     'menu.jsonc: monocle default layout row')

print("menu jsonc monocle row: %d edits applied" % changed)
