import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-network-status"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '    [[ $state == "connected" && ( $type == "wifi" || $type == "ethernet" ) ]] || continue\n'
new = ('    [[ $type == "wifi" || $type == "ethernet" ]] || continue\n'
       '    [[ $state == "connected" || $state == "connected (externally)" ]] || continue\n')
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: network-status recognizes externally connected Wi-Fi adapters (#25494)")
elif new in s:
    print("network-status external links: already present, skipping")
else:
    sys.exit("ERROR: network-status anchor not found")
