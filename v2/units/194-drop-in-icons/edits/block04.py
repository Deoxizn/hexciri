import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-set-icons"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = 'search_dirs+=("$BUILT_IN_SET" "$USER_SET")\n'
new = '''search_dirs+=("$BUILT_IN_SET" "$USER_SET")
# A theme's own icons are drawn instead of the set.
if [[ -d $THEME/icons ]]; then
  search_dirs=("$THEME/icons")
fi
'''
if "A theme's own icons are drawn instead of the set." in s:
    print("hexciri-theme-set-icons theme icons already present, skipping")
elif s.count(old) != 1:
    sys.exit("ERROR: hexciri-theme-set-icons search_dirs anchor occurs %d times, want 1" % s.count(old))
else:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    print("patched: hexciri-theme-set-icons uses a theme's own icons")
