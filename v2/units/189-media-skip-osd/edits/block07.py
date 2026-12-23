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


edit('shell/plugins/services/media/MediaModel.js',
     '  if (action === "lower") return { percent: Math.max(percent - 5, 0), muted: false }\n  if (action === "mute-toggle") return { percent: percent, muted: !muted }\n  return null\n}\n\nfunction volumeOsdIcon(percent, muted) {\n',
     '  if (action === "lower") return { percent: Math.max(percent - 5, 0), muted: false }\n  if (action === "mute-toggle") return { percent: percent, muted: !muted }\n  return null\n}\n\n// A press for another output isn\'t a bounce, even within the previous output\'s 250 ms.\nfunction muteBounced(last, sink, now) {\n  return !!last && last.sink === sink && now >= last.at && now - last.at < 250\n}\n\nfunction volumeOsdIcon(percent, muted) {\n',
     'shell/plugins/services/media/MediaModel.js hunk 1')

edit('shell/plugins/services/media/MediaModel.js',
     '    osdMessage: osdMessage,\n    skipLanded: skipLanded,\n    volumeKeyStep: volumeKeyStep,\n    volumeOsdIcon: volumeOsdIcon\n  }\n}\n',
     '    osdMessage: osdMessage,\n    skipLanded: skipLanded,\n    volumeKeyStep: volumeKeyStep,\n    muteBounced: muteBounced,\n    volumeOsdIcon: volumeOsdIcon\n  }\n}\n',
     'shell/plugins/services/media/MediaModel.js hunk 2')

edit('shell/plugins/services/media/Service.qml',
     '    if (!step) return false\n\n    if (action === "mute-toggle") {\n      // Some keyboards bounce the mute key; the script ignores a second\n      // toggle within 250ms too.\n      var now = Date.now()\n      if (now - lastMuteToggle < 250) return true\n      lastMuteToggle = now\n      audio.muted = step.muted\n    } else {\n      audio.muted = false\n',
     '    if (!step) return false\n\n    if (action === "mute-toggle") {\n      var now = Date.now()\n      if (MediaModel.muteBounced(lastMuteToggle, volumeSink.name, now)) return true\n      lastMuteToggle = { sink: volumeSink.name, at: now }\n      audio.muted = step.muted\n    } else {\n      audio.muted = false\n',
     'shell/plugins/services/media/Service.qml hunk 3')

print("Group B 24311+24307: %d edits applied" % changed)
