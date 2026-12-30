import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-brightness-display-ddc"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '    if [[ $cached_value =~ ^[0-9]+$ ]] && (( now - cached_value < unavailable_cache_seconds )); then\n'
new = '    if [[ $cached_value =~ ^[0-9]+$ ]] && (( cached_value <= now && now - cached_value < unavailable_cache_seconds )); then\n'
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: brightness-display-ddc retries after clock moves backwards (#25424)")
elif new in s:
    print("brightness-display-ddc clock: already present, skipping")
else:
    sys.exit("ERROR: brightness-display-ddc anchor not found")
