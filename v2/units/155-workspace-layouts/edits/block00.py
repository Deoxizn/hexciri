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


edit('bin/hexciri-hyprland-workspace-layout-current',
     '# omarchy:summary=Print the layout of a workspace: dwindle, floating, or scrolling\n',
     '# omarchy:summary=Print the layout of a workspace: dwindle, floating, monocle, or scrolling\n',
     'layout-current: summary includes monocle')

edit('bin/hexciri-hyprland-workspace-layout-default',
     '# omarchy:summary=Show or set the layout of workspaces without one of their own: dwindle, floating, or scrolling\n# omarchy:args=[dwindle|floating|scrolling]\n',
     '# omarchy:summary=Show or set the layout of workspaces without one of their own: dwindle, floating, monocle, or scrolling\n# omarchy:args=[dwindle|floating|monocle|scrolling]\n',
     'layout-default: header includes monocle')

edit('bin/hexciri-hyprland-workspace-layout-default',
     '  floating) MESSAGE=$(hexciri-i18n layout.defaultFloating) ;;\n  *)\n    echo "Usage: hexciri-hyprland-workspace-layout-default [dwindle|floating|scrolling]" >&2\n',
     '  floating) MESSAGE=$(hexciri-i18n layout.defaultFloating) ;;\n  monocle) MESSAGE=$(hexciri-i18n layout.defaultMonocle) ;;\n  *)\n    echo "Usage: hexciri-hyprland-workspace-layout-default [dwindle|floating|monocle|scrolling]" >&2\n',
     'layout-default: monocle choice and usage')

edit('bin/hexciri-hyprland-workspace-layout-toggle',
     '# omarchy:summary=Cycle the current active workspace through the dwindle, floating, and scrolling layouts, or set one\n# omarchy:args=[back|dwindle|floating|scrolling]\n',
     '# omarchy:summary=Cycle the current active workspace through the dwindle, monocle, floating, and scrolling layouts, or set one\n# omarchy:args=[back|dwindle|floating|monocle|scrolling]\n',
     'layout-toggle: header includes monocle')

edit('bin/hexciri-hyprland-workspace-layout-toggle',
     'if [[ ! $TARGET =~ ^(next|back|dwindle|floating|scrolling)$ ]]; then\n  echo "Usage: hexciri-hyprland-workspace-layout-toggle [back|dwindle|floating|scrolling]" >&2\n',
     'if [[ ! $TARGET =~ ^(next|back|dwindle|floating|monocle|scrolling)$ ]]; then\n  echo "Usage: hexciri-hyprland-workspace-layout-toggle [back|dwindle|floating|monocle|scrolling]" >&2\n',
     'layout-toggle: accept monocle target')

edit('bin/hexciri-hyprland-workspace-layout-toggle',
     '  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=scrolling ;;\n    scrolling) NEW_MODE=floating ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelif [[ $TARGET == "next" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=floating ;;\n    floating) NEW_MODE=scrolling ;;\n    *) NEW_MODE=dwindle ;;\n  esac\n',
     '  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=scrolling ;;\n    scrolling) NEW_MODE=floating ;;\n    floating) NEW_MODE=monocle ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelif [[ $TARGET == "next" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=monocle ;;\n    monocle) NEW_MODE=floating ;;\n    floating) NEW_MODE=scrolling ;;\n    *) NEW_MODE=dwindle ;;\n  esac\n',
     'layout-toggle: cycle dwindle -> monocle -> floating -> scrolling')

edit('bin/hexciri-hyprland-workspace-layout-toggle',
     '  scrolling)\n    SET_MESSAGE=$(hexciri-i18n layout.workspaceScrolling)\n    UNSAVED_MESSAGE=$(hexciri-i18n layout.workspaceScrollingUnsaved)\n    ;;\n  *)\n    SET_MESSAGE=$(hexciri-i18n layout.workspaceFloating)\n',
     '  scrolling)\n    SET_MESSAGE=$(hexciri-i18n layout.workspaceScrolling)\n    UNSAVED_MESSAGE=$(hexciri-i18n layout.workspaceScrollingUnsaved)\n    ;;\n  monocle)\n    SET_MESSAGE=$(hexciri-i18n layout.workspaceMonocle)\n    UNSAVED_MESSAGE=$(hexciri-i18n layout.workspaceMonocleUnsaved)\n    ;;\n  *)\n    SET_MESSAGE=$(hexciri-i18n layout.workspaceFloating)\n',
     'layout-toggle: announce monocle')

edit('shell/plugins/dock/DockWindow.qml',
     '        model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["floating", Commons.I18n.t("dock.layoutFloating")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")]]\n',
     '        model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["monocle", Commons.I18n.t("dock.layoutMonocle")], ["floating", Commons.I18n.t("dock.layoutFloating")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")]]\n',
     'DockWindow: monocle layout menu item')

print("monocle workspace layouts: %d edits applied" % changed)
