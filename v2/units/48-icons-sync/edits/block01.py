import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-icons-set"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = """# The theme in use supplies the colors the set is drawn in.
hexciri-theme-set-icons
# Re-theme generated icons for the new set (patch 48).
hexciri-icons-sync || true
"""
new = """# The theme in use supplies the colors the set is drawn in, or has icons of its own.
hexciri-theme-set-icons || exit 1

if [[ -d $CURRENT/theme/icons ]]; then
  hexciri-notification-send -u low -g 󰠱 "$(hexciri-i18n icons.themed)" "$(hexciri-i18n icons.themedBody)" || true
fi
# Re-theme generated icons for the new set (patch 48).
hexciri-icons-sync || true
"""
if "icons.themed" in s:
    print("hexciri-icons-set themed icons notice already present, skipping")
elif s.count(old) != 1:
    sys.exit("ERROR: hexciri-icons-set anchor occurs %d times, want 1" % s.count(old))
else:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    print("patched: hexciri-icons-set propagates draw failure and notes theme icons")
