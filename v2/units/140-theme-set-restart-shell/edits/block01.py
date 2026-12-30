import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-toggle-theme-sync"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = "hexciri-toggle herdr-theme-sync\n"
new = "hexciri-toggle herdr-theme-sync || exit 1\n"
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: toggle-theme-sync only announces on success (#24719)")
elif new in s:
    print("toggle-theme-sync success guard: already present, skipping")
else:
    sys.exit("ERROR: toggle-theme-sync anchor not found")
