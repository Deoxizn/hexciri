import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-audio-output-switch"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


edit('  hexciri-osd -m "$(hexciri-i18n audio.noDevices)"\n',
     '  hexciri-osd -i volume-muted -m "$(hexciri-i18n audio.noDevices)"\n',
     'audio-output-switch: muted icon with no devices')

print("audio-output-switch no-devices OSD: %d edits applied" % changed)
