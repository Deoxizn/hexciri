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


# Restore the media/OSD half of upstream #22773 (the original block02.py was
# overwritten by the tray fix): bind XF86PerformanceMode to the profile cycle
# command and give the three profile OSD names their icons.
edit("default/hypr/bindings/media.lua",
     'o.bind("XF86KbdLightOnOff", "Keyboard backlight cycle", "hexciri-brightness-keyboard cycle", { locked = true })\n',
     'o.bind("XF86KbdLightOnOff", "Keyboard backlight cycle", "hexciri-brightness-keyboard cycle", { locked = true })\n'
     'o.bind("XF86PerformanceMode", "Cycle power profile", "hexciri-powerprofiles-cycle", { locked = true })\n',
     "media: XF86PerformanceMode cycles the power profile")

edit("shell/plugins/osd/OsdModel.js",
     '  if (n === "shutdown" || n === "power" || n === "poweroff") return "󰐥"\n',
     '  if (n === "shutdown" || n === "power" || n === "poweroff") return "󰐥"\n'
     '  if (n === "power-profile-power-saver") return "󰌪"\n'
     '  if (n === "power-profile-balanced") return "󰊚"\n'
     '  if (n === "power-profile-performance") return "󰓅"\n',
     "OSD: power profile icons")

print("22773 media/OSD restore: %d edits applied" % changed)
