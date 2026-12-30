import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-capture-screenrecording"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = ('  local filename="$OUTPUT_DIR/screenrecording-$(date +\'%Y-%m-%d_%H-%M-%S\').mp4"\n'
       '  local backend pid=""\n')
new = ('  local timestamp filename suffix=0 backend pid=""\n'
       '  timestamp=$(date +\'%Y-%m-%d_%H-%M-%S\')\n'
       '  filename="$OUTPUT_DIR/screenrecording-$timestamp.mp4"\n'
       '  while [[ -e $filename || -L $filename ]]; do\n'
       '    ((++suffix))\n'
       '    filename="$OUTPUT_DIR/screenrecording-$timestamp-$suffix.mp4"\n'
       '  done\n')

if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: screenrecording keeps existing recordings on clock repeat (#24822)")
elif new.replace('    local backend pid=""\n', '') in s:
    print("screenrecording clock-repeat: already present, skipping")
else:
    sys.exit("ERROR: screenrecording clock-repeat anchor not found")
