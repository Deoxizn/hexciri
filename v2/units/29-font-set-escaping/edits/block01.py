import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-font-set"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = """</fontconfig>
XML

hexciri-restart-shell
"""
new = """</fontconfig>
XML

# A font picked while the theme brings one for terminals takes its place. The
# theme's titlebars keep theirs.
theme_fonts=~/.local/state/hexciri/current/theme/unpacked/fontconfig.conf
if grep -q 'prgname"><string>Hyprland<' "$theme_fonts" 2>/dev/null; then
  sed -i '/name="prgname"/{/prgname"><string>Hyprland</!d}' "$theme_fonts"
else
  rm -f "$theme_fonts"
fi

hexciri-restart-shell
"""
if "theme_fonts=~/.local/state/hexciri/current/theme/unpacked/fontconfig.conf" in s:
    print("hexciri-font-set theme font cleanup already present, skipping")
elif s.count(old) != 1:
    sys.exit("ERROR: hexciri-font-set XML anchor occurs %d times, want 1" % s.count(old))
else:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    print("patched: hexciri-font-set takes over just the theme's terminal rules")
