import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-toggle-suspend"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = "omarchy-toggle suspend-off\n".replace("omarchy","hexciri")
# use hexciri form
old = "hexciri-toggle suspend-off\n"
new = "hexciri-toggle suspend-off || exit 1\n"
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: toggle-suspend reports failed state save (#24837)")
elif new in s:
    print("toggle-suspend success guard: already present, skipping")
else:
    sys.exit("ERROR: toggle-suspend anchor not found")
