import sys

root = sys.argv[1]
fp = root + "/default/hypr/bindings/media.lua"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = 'o.bind("XF86MonBrightnessDown", "Brightness down", { brightness = "lower" }, { locked = true, repeating = true })\n'
new = ('o.bind("XF86MonBrightnessDown", "Brightness down", { brightness = "lower" }, { locked = true, repeating = true })\n'
       '-- On release, as Hyprland lights the display again on any key event.\n'
       'o.bind("XF86MonBrightnessDown", "Screen off at minimum brightness", [[(( $(hexciri-brightness-display) <= 1 )) && hyprctl dispatch \'hl.dsp.dpms({ action = "disable" })\']], { locked = true, release = true })\n')
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: media.lua turns screen off at minimum brightness (#25183)")
elif new in s:
    print("media.lua screen-off: already present, skipping")
else:
    sys.exit("ERROR: media.lua brightness anchor not found")
