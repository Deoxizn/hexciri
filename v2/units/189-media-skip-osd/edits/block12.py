import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-audio-output-volume"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '  step="${BASH_REMATCH[2]}"\n'
new = '  step=$((10#${BASH_REMATCH[2]}))\n'
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: audio-output-volume reads zero-padded steps as decimal (#24665)")
elif new in s:
    print("audio-output-volume padded steps: already present, skipping")
else:
    sys.exit("ERROR: audio-output-volume step anchor not found")
