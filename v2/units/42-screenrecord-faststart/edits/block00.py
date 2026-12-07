import sys

root = sys.argv[1]
changed = []

REC = "bin/hexciri-capture-screenrecording"

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    (REC,
     '  # Trim the first frame, and normalize audio to -14 LUFS if present, in a single pass\n  local args=(-y -ss 0.1 -i "$latest" "${video_codec[@]}")',
     '  # Trim the first frame, normalize audio to -14 LUFS if present, and move the MP4 index to the\n  # front so browsers can start playing before the whole file downloads, in a single pass.\n  local args=(-y -ss 0.1 -i "$latest" "${video_codec[@]}" -movflags +faststart)',
     "screenrecord: finalize adds -movflags +faststart"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("screenrecord-faststart patch: %d file edits applied" % len(changed))
