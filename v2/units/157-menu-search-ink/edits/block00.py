import sys

root = sys.argv[1]
fp = root + "/shell/plugins/menu/Menu.qml"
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


edit('  property int cardWidth: Math.min(root.dmenuActive ? Style.space(root.dmenuWidth) : ((root.activeMenu === "trigger.capture.screenrecord" || root.activeMenu === "appearance.font" || root.activeMenu === "update.kernel") ? Style.space(520) : Style.space(300)), panel.width - Style.gapsOut * 2)\n',
     '  readonly property var menuConfig: shell && shell.shellConfig && shell.shellConfig.menu\n'
     '    ? shell.shellConfig.menu : (shell && shell.menuConfig ? shell.menuConfig : ({}))\n'
     '  property int cardWidth: Math.min(Style.space(root.dmenuActive ? root.dmenuWidth : MenuModel.cardWidth(root.menuConfig.width, (root.activeMenu === "trigger.capture.screenrecord" || root.activeMenu === "appearance.font" || root.activeMenu === "update.kernel") ? 520 : 300)), panel.width - Style.gapsOut * 2)\n',
     'Menu.qml: menu.width widens menus, never below own width')

print("menu widen config: %d edits applied" % changed)
