import sys

root = sys.argv[1]
fp = root + "/default/hypr/apps/hexciri-shell.lua"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = "hl.layer_rule({ match = { namespace = \"^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-clipboard|hexciri-keyboard-panel|hexciri-osd|hexciri-reminders|hexciri-network-qr|hexciri-dock|hexciri-dock-preview|hexciri-dock-apps)$\" }, no_anim = true, animation = \"none\" })\n"
new = "hl.layer_rule({ match = { namespace = \"^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-clipboard|hexciri-keyboard-panel|hexciri-notifications|hexciri-osd|hexciri-reminders|hexciri-network-qr|hexciri-dock|hexciri-dock-preview|hexciri-dock-apps)$\" }, no_anim = true, animation = \"none\" })\n"
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: shell keeps Hyprland from animating notification window (#25604)")
elif new in s:
    print("shell notification no_anim: already present, skipping")
else:
    sys.exit("ERROR: hexciri-shell.lua anchor not found")
