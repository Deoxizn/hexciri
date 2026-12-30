import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-network-status"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# PR #25853: skip link queries for disconnected Wi-Fi.
old = ('  nm=$(nmcli -t -f GENERAL.STATE,GENERAL.CONNECTION dev show "$device" 2>/dev/null)\n'
       '  state=$(awk -F: \'$1 == "GENERAL.STATE" { print $2; exit }\' <<<"$nm")\n'
       '  ssid=$(awk -F: \'$1 == "GENERAL.CONNECTION" { print $2; exit }\' <<<"$nm")\n'
       '  signal=$(nmcli -t -f IN-USE,SIGNAL dev wifi list ifname "$device" --rescan no 2>/dev/null | awk -F: \'$1 == "*" { print $2; exit }\')\n'
       '  freq=$(iw dev "$device" link 2>/dev/null | awk \'/freq:/ { print $2; exit }\')\n'
       '\n'
       '  if [[ $state != 100* ]]; then\n'
       '    printf \'disconnected\\t\\t\\t\\n\'\n'
       '    return\n'
       '  fi\n'
       '\n'
       '  printf \'wifi\\t%s\\t%s\\t%s\\n\' "${ssid:-$device}" "$signal" "$freq"\n')
new = ('  nm=$(nmcli -t -f GENERAL.STATE,GENERAL.CONNECTION dev show "$device" 2>/dev/null)\n'
       '  state=$(awk -F: \'$1 == "GENERAL.STATE" { print $2; exit }\' <<<"$nm")\n'
       '\n'
       '  if [[ $state != 100* ]]; then\n'
       '    printf \'disconnected\\t\\t\\t\\n\'\n'
       '    return\n'
       '  fi\n'
       '\n'
       '  ssid=$(awk -F: \'$1 == "GENERAL.CONNECTION" { print $2; exit }\' <<<"$nm")\n'
       '  signal=$(nmcli -t -f IN-USE,SIGNAL dev wifi list ifname "$device" --rescan no 2>/dev/null | awk -F: \'$1 == "*" { print $2; exit }\')\n'
       '  freq=$(iw dev "$device" link 2>/dev/null | awk \'/freq:/ { print $2; exit }\')\n'
       '\n'
       '  printf \'wifi\\t%s\\t%s\\t%s\\n\' "${ssid:-$device}" "$signal" "$freq"\n')
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: network-status skips link queries for disconnected Wi-Fi (#25853)")
elif new in s:
    print("network-status disconnected skip: already present, skipping")
else:
    sys.exit("ERROR: network-status anchor not found")
