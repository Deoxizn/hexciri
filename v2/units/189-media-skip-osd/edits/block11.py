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


# Port of upstream PR #24339: drop delayed skip feedback when media player closes.
edit("shell/plugins/services/media/MediaModel.js",
     "function osdMessage(player, fallback) {\n",
     """// A closed player's timeout can cover a newer OSD. A player that
// opens under the same name doesn't own the old skip.
function pendingSkip(skip, players) {
  return skip && skip.player && players.indexOf(skip.player) !== -1 ? skip : null
}

function osdMessage(player, fallback) {
""",
     "MediaModel.js adds pendingSkip")

edit("shell/plugins/services/media/MediaModel.js",
     "    osdMessage: osdMessage,\n",
     "    osdMessage: osdMessage,\n    pendingSkip: pendingSkip,\n",
     "MediaModel.js exports pendingSkip")

edit("shell/plugins/services/media/Service.qml",
     "  onPlayersChanged: root.syncPlayingOrder()\n",
     "  onPlayersChanged: {\n    root.syncPlayingOrder()\n    root.pendingTrackOsd = MediaModel.pendingSkip(root.pendingTrackOsd, root.players)\n  }\n",
     "Service.qml drops stale skip on player close")

print("media-skip-pending: %d edits applied" % changed)