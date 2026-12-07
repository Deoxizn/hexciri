import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('bin/hexciri-hyprland-workspace-layout-current',
     '# omarchy:summary=Print the layout of a workspace: dwindle, scrolling, or floating', '# omarchy:summary=Print the layout of a workspace: dwindle, floating, or scrolling',
     'layout-current: summary order'),
    ('bin/hexciri-hyprland-workspace-layout-default',
     '# omarchy:summary=Show or set the layout of workspaces without one of their own: dwindle, scrolling, or floating', '# omarchy:summary=Show or set the layout of workspaces without one of their own: dwindle, floating, or scrolling',
     'layout-default: summary order'),
    ('bin/hexciri-hyprland-workspace-layout-default',
     '# omarchy:args=[dwindle|scrolling|floating]', '# omarchy:args=[dwindle|floating|scrolling]',
     'layout-default: args order'),
    ('bin/hexciri-hyprland-workspace-layout-default',
     'echo "Usage: hexciri-hyprland-workspace-layout-default [dwindle|scrolling|floating]" >&2', 'echo "Usage: hexciri-hyprland-workspace-layout-default [dwindle|floating|scrolling]" >&2',
     'layout-default: usage order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     '# omarchy:summary=Cycle the current active workspace through the dwindle, scrolling, and floating layouts, or set one', '# omarchy:summary=Cycle the current active workspace through the dwindle, floating, and scrolling layouts, or set one',
     'layout-toggle: summary order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     '# omarchy:args=[back|dwindle|scrolling|floating]', '# omarchy:args=[back|dwindle|floating|scrolling]',
     'layout-toggle: args order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     'if [[ ! $TARGET =~ ^(next|back|dwindle|scrolling|floating)$ ]]; then', 'if [[ ! $TARGET =~ ^(next|back|dwindle|floating|scrolling)$ ]]; then',
     'layout-toggle: target regex order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     'echo "Usage: hexciri-hyprland-workspace-layout-toggle [back|dwindle|scrolling|floating]" >&2', 'echo "Usage: hexciri-hyprland-workspace-layout-toggle [back|dwindle|floating|scrolling]" >&2',
     'layout-toggle: usage order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     'if [[ $TARGET == "back" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=floating ;;\n    floating) NEW_MODE=scrolling ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelif [[ $TARGET == "next" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=scrolling ;;\n    scrolling) NEW_MODE=floating ;;\n    *) NEW_MODE=dwindle ;;\n  esac', 'if [[ $TARGET == "back" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=scrolling ;;\n    scrolling) NEW_MODE=floating ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelif [[ $TARGET == "next" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=floating ;;\n    floating) NEW_MODE=scrolling ;;\n    *) NEW_MODE=dwindle ;;\n  esac',
     'layout-toggle: cycle order is dwindle, floating, scrolling'),
    ('default/i18n/en/menu.json',
     '  "appearance.workspace-layout.scrolling": {\n    "label": "Scrolling"\n  },\n  "appearance.workspace-layout.floating": {\n    "label": "Floating"\n  },', '  "appearance.workspace-layout.floating": {\n    "label": "Floating"\n  },\n  "appearance.workspace-layout.scrolling": {\n    "label": "Scrolling"\n  },',
     'menu.json: layout order floating before scrolling'),
    ('default/hexciri/hexciri-menu.jsonc',
     '  "appearance.workspace-layout.scrolling": {"icon":"\U000f0765","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"scrolling\\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},\n  "appearance.workspace-layout.floating": {"icon":"\U000f0536","label":"Floating","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"floating\\" ]]","action":"hexciri-hyprland-workspace-layout-default floating"},', '  "appearance.workspace-layout.floating": {"icon":"\U000f0536","label":"Floating","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"floating\\" ]]","action":"hexciri-hyprland-workspace-layout-default floating"},\n  "appearance.workspace-layout.scrolling": {"icon":"\U000f0765","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"scrolling\\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},',
     'hexciri-menu.jsonc: layout rows floating before scrolling'),
    ('shell/plugins/dock/DockWindow.qml',
     'model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")], ["floating", Commons.I18n.t("dock.layoutFloating")]]', 'model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["floating", Commons.I18n.t("dock.layoutFloating")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")]]',
     'DockWindow: layout menu order'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 155: %d file edits applied" % len(changed))
