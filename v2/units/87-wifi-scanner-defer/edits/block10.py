import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-network-band"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# PR #24597: match the full Wi-Fi network name when offering bands.
old1 = ('  ssid=$(awk \'/SSID:/ { sub(/.*SSID: /, ""); print; exit }\' <<<"$link")\n'
        '  freq=$(awk \'/freq:/ { print $2; exit }\' <<<"$link")\n')
new1 = ('  ssid=$(awk \'sub(/^[[:space:]]*SSID: /, "") { print; exit }\' <<<"$link")\n'
        '  freq=$(awk \'$1 == "freq:" { print $2; exit }\' <<<"$link")\n')
if old1 in s:
    s = s.replace(old1, new1, 1)
    print("patched: network-band read_link matches SSID/freq precisely")
elif new1 in s:
    print("network-band read_link: already present, skipping")
else:
    sys.exit("ERROR: network-band read_link anchor not found")

old2 = ('''    # SSID is queried last so one containing ':' can be reassembled verbatim.
    # It reaches awk through the environment, not -v, which would expand
    # backslash escapes in an SSID that contains one.
    nm_get FREQ,SSID dev wifi list ifname "$device" --rescan no |
      want="$ssid" awk -F: '
        BEGIN { want = ENVIRON["want"] }
        {
          name = $2
          for (i = 3; i <= NF; i++) name = name ":" $i
          if (name == want) print $1
        }' |
      while read -r freq; do band_for_freq "$freq" || true; done''')
new2 = ('''    # Take everything after the first colon as text. Comparing fields
    # directly lets awk treat distinct SSIDs like 001 and 1 as equal.
    # It reaches awk through the environment, not -v, which would expand
    # backslash escapes in an SSID that contains one.
    nm_get FREQ,SSID dev wifi list ifname "$device" --rescan no |
      want="$ssid" awk -F: '
        BEGIN { want = ENVIRON["want"] }
        NF >= 2 && substr($0, index($0, ":") + 1) == want { print $1 }' |
      while read -r freq; do band_for_freq "$freq" || true; done''')
if old2 in s:
    s = s.replace(old2, new2, 1)
    print("patched: network-band available_bands matches full SSID")
elif new2 in s:
    print("network-band available_bands: already present, skipping")
else:
    sys.exit("ERROR: network-band available_bands anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
