import sys

root = sys.argv[1]
fp = root + "/default/hypr/apps/hexciri-shell.lua"

# Upstream #23661: the toast deck stays mapped, so a bar panel opened later
# covers toasts on the same Hyprland overlay layer. Draw the panel and its
# other-output dismissal surfaces earlier.
OLD = """hl.layer_rule({ match = { namespace = "^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-clipboard|hexciri-keyboard-panel|hexciri-osd|hexciri-reminders|hexciri-network-qr|hexciri-dock|hexciri-dock-preview|hexciri-dock-apps)$" }, no_anim = true, animation = "none" })
"""
NEW = OLD + """
-- Hyprland draws higher-order layers first within the same layer. Keep bar
-- panels and their dismissal surfaces behind the notification deck.
hl.layer_rule({ match = { namespace = "^hexciri-keyboard-panel(-dismiss)?$" }, order = 1 })
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("keyboard panel layer order: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): layer order" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: keyboard panel stays behind notification toasts")
print("toast layer order: done")
