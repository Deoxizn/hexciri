import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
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


edit('shell/plugins/services/media/Service.qml',
     '    var audio = volumeSink && volumeSink.audio\n    if (!audio) return false\n\n    var step = MediaModel.volumeKeyStep(action, Math.round(audio.volume * 100), audio.muted)\n    if (!step) return false\n\n    if (action === "mute-toggle") {\n',
     '    var audio = volumeSink && volumeSink.audio\n    if (!audio) return false\n\n    var percent = audio.volume * 100\n    var step = MediaModel.volumeKeyStep(action, percent, audio.muted)\n    if (!step) return false\n\n    if (action === "mute-toggle") {\n',
     'shell/plugins/services/media/Service.qml hunk 1')

print("group D 189-media-skip-osd: %d edits applied" % changed)
