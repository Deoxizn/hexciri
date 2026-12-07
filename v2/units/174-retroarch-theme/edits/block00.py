import sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-theme-set",
     "  hexciri-theme-set-obsidian\n",
     "  hexciri-theme-set-obsidian\n"
     "  hexciri-theme-set-retroarch\n",
     "theme-set: retroarch in other_theme_commands"),
    ("bin/hexciri-install-gaming-retroarch",
     '# XMB is the classic PS3-style menu (vs. ozone/rgui/glui)\n'
     'set_cfg menu_driver "xmb"\n',
     '# RGUI is the 240-line pixel menu (vs. xmb/ozone/glui), drawn as Sunset Grid in\n'
     '# the colors of the current theme by hexciri-theme-set-retroarch.\n'
     'set_cfg menu_driver "rgui"\n'
     'set_cfg rgui_menu_color_theme "0"\n'
     'set_cfg rgui_menu_theme_preset "$HOME/.config/retroarch/hexciri/rgui-theme.cfg"\n'
     '# The menu\'s shape follows the focused monitor as it is turned: 4:3, 16:9, 16:10 or 21:9.\n'
     "menu_aspect=$(hyprctl monitors -j 2>/dev/null | jq -r 'first(.[] | select(.focused)) | if ((.transform // 0) % 2) == 1 then .height * 100 / .width else .width * 100 / .height end | floor' 2>/dev/null || true)\n"
     'if [[ ! $menu_aspect =~ ^[0-9]+$ ]] || (( menu_aspect < 150 )); then\n'
     '  set_cfg rgui_aspect_ratio "0"\n'
     'elif (( menu_aspect < 170 )); then\n'
     '  set_cfg rgui_aspect_ratio "3"\n'
     'elif (( menu_aspect < 200 )); then\n'
     '  set_cfg rgui_aspect_ratio "1"\n'
     'else\n'
     '  set_cfg rgui_aspect_ratio "5"\n'
     'fi\n'
     'set_cfg rgui_particle_effect "5"\n'
     'set_cfg menu_rgui_shadows "true"\n'
     '\n'
     '# Box art beside each game in a playlist, fetched as the list is browsed and\n'
     '# scaled down smoothly rather than by dropping pixels.\n'
     'set_cfg rgui_inline_thumbnails "true"\n'
     'set_cfg rgui_thumbnail_downscaler "2"\n'
     'set_cfg network_on_demand_thumbnails "true"\n'
     'hexciri-theme-set-retroarch\n',
     "install-gaming-retroarch: RGUI Sunset Grid menu"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("RetroArch theme edits: %d applied" % len(changed))
