import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-system-lid-inhibit"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''  jq -e --arg outputs "$outputs" \\
    '($outputs | split("\\n")) as $names | any(.[]; .disabled == false and (.name | IN($names[])))' \\
    <<<"$monitors" >/dev/null 2>&1
'''
new = '''  # No result (jq exit 4) leaves the inhibitor alone, unlike a confirmed false.
  jq -se --arg outputs "$outputs" '
    select(length == 1) | .[0] |
    select(type == "array" and all(.[]; (.name | type) == "string" and (.disabled | type) == "boolean")) |
    ($outputs | split("\\n")) as $names |
    any(.[]; .disabled == false and (.name | IN($names[])))
  ' \\
    <<<"$monitors" >/dev/null 2>&1
'''
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: lid-inhibit keeps inhibitor on incomplete monitor replies (#25496)")
elif "select(length == 1)" in s:
    print("lid-inhibit incomplete replies: already present, skipping")
else:
    sys.exit("ERROR: lid-inhibit anchor not found")
