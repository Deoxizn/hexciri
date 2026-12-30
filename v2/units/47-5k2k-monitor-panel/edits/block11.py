import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hyprland-monitor-layout"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = 'hyprctl eval "$expr" >/dev/null\n'
new = 'hyprctl eval "$expr" >/dev/null || exit 1\n'
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: monitor-layout keeps saved positions when hyprctl eval fails (#25036)")
elif new in s:
    print("monitor-layout eval failure: already present, skipping")
else:
    sys.exit("ERROR: monitor-layout anchor not found")
