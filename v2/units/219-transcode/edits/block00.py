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


# Port of upstream PRs #24360-61: transcode to phone/browser-playable formats.
edit("bin/hexciri-transcode",
     '    magick "$input" -resize "$resize" -quality 85 -strip "$output"',
     '    magick "$input" -resize "$resize" -background white -alpha remove -quality 85 -strip "$output"',
     "transcode: transparent pictures on white for JPG")

edit("bin/hexciri-transcode",
     '      ffmpeg -i "$input" -vf "$scale" -c:v libx265 -preset slow -crf 24 -c:a aac -b:a 192k -movflags +faststart "$output"',
     '      ffmpeg -i "$input" -vf "$scale,format=yuv420p|yuv420p10le" -c:v libx265 -preset slow -crf 24 -c:a aac -b:a 192k -movflags +faststart "$output"',
     "transcode: yuv420p for phone/browser playback (HEVC)")

edit("bin/hexciri-transcode",
     '      ffmpeg -i "$input" -vf "$scale" -c:v libx264 -preset fast -crf 23 -c:a aac -b:a 192k -movflags +faststart "$output"',
     '      ffmpeg -i "$input" -vf "$scale,format=yuv420p" -c:v libx264 -preset fast -crf 23 -c:a aac -b:a 192k -movflags +faststart "$output"',
     "transcode: yuv420p for phone/browser playback (H.264)")

print("transcode: %d edits applied" % changed)
