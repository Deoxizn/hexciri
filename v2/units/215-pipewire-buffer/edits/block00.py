import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Port of upstream PR #24323: let PipeWire choose the graph quantum.
edit("bin/hexciri-capture-screenrecording",
     '      if m=$(pactl load-module module-loopback source="${sink}.monitor" sink=omarchy_screenrec latency_msec=20 2>/dev/null); then',
     '      if m=$(pactl load-module module-loopback source="${sink}.monitor" sink=omarchy_screenrec 2>/dev/null); then',
     "screenrecording: drop latency_msec=20 (PipeWire chooses quantum)")

edit("bin/hexciri-capture-screenrecording",
     '      if m=$(pactl load-module module-loopback source="$source" sink=omarchy_screenrec latency_msec=20 2>/dev/null); then',
     '      if m=$(pactl load-module module-loopback source="$source" sink=omarchy_screenrec 2>/dev/null); then',
     "screenrecording: drop latency_msec=20 (PipeWire chooses quantum, mic)")

print("pipewire-buffer: %d edits applied" % changed)
