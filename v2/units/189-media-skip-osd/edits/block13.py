import sys

root = sys.argv[1]
fp = root + "/shell/plugins/services/media/MediaModel.js"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# 1. streamLabelKey unicode handling
old1 = '  key = key.replace(/[^a-z0-9]+/g, "")\n'
new1 = '  key = key.replace(/[^a-z0-9\\u0080-\\uffff]+/g, " ").trim()\n'
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if new1 not in s:
        sys.exit("ERROR: streamLabelKey anchor not found")

# 2. playerHasPlaybackStream rewrite
old2 = '''function playerHasPlaybackStream(player, playbackStreams) {
  var playerKey = streamLabelKey(playerAppLabel(player))
  if (!playerKey) return false

  var streams = Array.isArray(playbackStreams) ? playbackStreams : []
  for (var i = 0; i < streams.length; i++) {
    var streamKey = streamLabelKey(rawStreamLabel(streams[i]))
    if (!streamKey) continue
    if (streamKey === playerKey
        || streamKey.indexOf(playerKey) !== -1
        || playerKey.indexOf(streamKey) !== -1)
      return true
  }

  return false
}
'''
new2 = '''function playerHasPlaybackStream(player, playbackStreams) {
  var app = streamLabelKey(playerAppLabel(player))
  var identity = streamLabelKey(player && player.identity)
  if (!app && !identity) return false

  // Keep qualified names like "Chromium Browser" and "org.mozilla.firefox"
  // related without treating mpv as a stream belonging to mpvnet.
  function containsName(label, key) {
    var compact = key.replace(/ /g, "")
    var words = label.split(" ")
    for (var i = 0; i < words.length; i++) {
      var candidate = ""
      for (var j = i; j < words.length && candidate.length < compact.length; j++) {
        candidate += words[j]
        if (candidate === compact) return true
      }
    }
    return false
  }

  function matches(label, key) {
    return label && key && (containsName(label, key) || containsName(key, label))
  }

  var streams = Array.isArray(playbackStreams) ? playbackStreams : []
  for (var i = 0; i < streams.length; i++) {
    var id = nodeProps(streams[i])["application.id"]
    if (id && id === player.desktopEntry) return true
    var label = streamLabelKey(rawStreamLabel(streams[i]))
    if (matches(label, app) || (identity !== app && matches(label, identity))) return true
  }

  return false
}
'''
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "function containsName(label, key)" not in s:
        sys.exit("ERROR: playerHasPlaybackStream anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: MediaModel.js matches playback streams by identity (#24887)")
