import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-bar"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = "    first(.bar.layout[]?[]? | select(.id == $id) | .[$key] | select(. != null))\n"
new = "    first(.bar.layout[]?[]? | select(.id? == $id) | .[$key] | select(. != null))\n"
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: bar get skips shorthand widgets (#24757)")
elif new in s:
    print("bar get shorthand: already present, skipping")
else:
    sys.exit("ERROR: bar get anchor not found")
