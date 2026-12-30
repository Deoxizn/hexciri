import sys

root = sys.argv[1]
fp = root + "/shell/plugins/services/media/Service.qml"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''    var activeKey = playerKey(activePlayer)
    var index = 0
    for (var i = 0; i < list.length; i++) {
      if (playerKey(list[i]) === activeKey) {
        index = i
        break
      }
    }

    index = (index + delta + list.length) % list.length
    var current = activePlayer
    var next = list[index]
    var currentWasPlaying = current && current.isPlaying
    var currentKey = playerKey(current)
    var nextKey = playerKey(next)

    preferredPlayerKey = nextKey

    if (transferPlayback && currentWasPlaying && next && nextKey !== currentKey) {
      var nextWasPlaying = next.isPlaying
      var nextStarted = nextWasPlaying || playPlayer(next)
      if (nextStarted) pausePlayer(current)
    }
'''
new = '''    var current = activePlayer
    var activeKey = playerKey(current)
    // A stopped, unplayable source can still hold the active track.
    var index = delta > 0 ? -1 : 0
    for (var i = 0; i < list.length; i++) {
      if (playerKey(list[i]) === activeKey) {
        index = i
        break
      }
    }

    index = (index + delta + list.length) % list.length
    var next = list[index]
    var currentWasPlaying = current && current.isPlaying
    var nextKey = playerKey(next)

    if (nextKey === activeKey) return false
    if (transferPlayback && currentWasPlaying) {
      // Starting a second stream is not a transfer if the first cannot stop.
      if (!canHandleAction(current, "pause")) return false
      if (!next.isPlaying && !playPlayer(next)) return false
      pausePlayer(current)
    }
    preferredPlayerKey = nextKey
'''
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: Service.qml switchSource transfers cleanly (#24889)")
elif "var index = delta > 0 ? -1 : 0" in s:
    print("Service.qml switchSource: already present, skipping")
else:
    sys.exit("ERROR: Service.qml switchSource anchor not found")
