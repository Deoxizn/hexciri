import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-network-qr"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = ('if [[ -n $key_management && $key_management != "none" ]]; then\n'
       '  [[ -n $password ]] || { echo "Could not read the Wi-Fi password" >&2; exit 1; }\n'
       '  security=WPA\n')
new = ('if [[ $key_management == "owe" ]]; then\n'
       '  # NetworkManager can retain keys from a profile\'s previous security mode.\n'
       '  password=""\n'
       '  security=nopass\n'
       'elif [[ -n $key_management && $key_management != "none" ]]; then\n'
       '  [[ -n $password ]] || { echo "Could not read the Wi-Fi password" >&2; exit 1; }\n'
       '  security=WPA\n')
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: network-qr supports OWE networks (#25593)")
elif new in s:
    print("network-qr OWE support: already present, skipping")
else:
    sys.exit("ERROR: network-qr OWE anchor not found")
