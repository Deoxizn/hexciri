import os
import stat
import sys
import tempfile

fork = sys.argv[1]
js = fork + "/shell/plugins/services/media/MediaModel.js"
qml = fork + "/shell/plugins/services/media/Service.qml"

# Upstream #21837 (commit 82159a3e3): follow the player through quick
# skips in a row for the media skip OSD. A skip pressed while an earlier
# one is still landing reads the player mid-skip, so the OSD kept the
# earlier one's snapshot; it now shows the track a skip lands on, then
# keeps following the player for a while to land on the last one. The
# 120 ms poll is replaced by the player's own title/artist/playing
# signals, read once a metadata burst settles. Applies after block00
# (#21832): its OLD text is #21832's output.
#
# The fork rename turns omarchy-audio-output-volume into
# hexciri-audio-output-volume, so the skipLanded anchor next to the
# volume-key comment uses the renamed form.

# --- MediaModel.js replacements ---
OLD_JS_0 = r"""function osdMessage(player, fallback) {
  if (!player) return fallback
  var label = labelFor(player)
  if (label && player.trackArtist) return label + " - " + player.trackArtist
  return label || fallback
}

// What a volume key does to the output, by hexciri-audio-output-volume's rules:"""

NEW_JS_0 = r"""function osdMessage(player, fallback) {
  if (!player) return fallback
  var label = labelFor(player)
  if (label && player.trackArtist) return label + " - " + player.trackArtist
  return label || fallback
}

// Whether a skip has landed its player on a track other than the one in skip.message.
// Browsers clear a track's metadata for a moment mid-skip, so a blank title is not it yet.
// A browser also has one player for all its tabs, and reports another tab's paused media
// while the skipping tab stops, so a player that was playing must be playing again.
function skipLanded(skip, player) {
  if (!player || !player.trackTitle) return false
  if (skip.wasPlaying && !player.isPlaying) return false
  return osdMessage(player, "") !== skip.message
}

// What a volume key does to the output, by hexciri-audio-output-volume's rules:"""

OLD_JS_1 = r"""    trackSignature: trackSignature,
    trackChanged: trackChanged,
    labelFor: labelFor,
    osdMessage: osdMessage,"""

NEW_JS_1 = r"""    labelFor: labelFor,
    osdMessage: osdMessage,
    skipLanded: skipLanded,"""

# --- MediaModel.js removals: the NEW text is a substring of the OLD
# text (a surviving neighbour), so the skip test is "OLD absent", not
# "NEW present" (which would report done when it never ran).
OLD_JS_R0 = r"""}

function trackSignature(player) {
  if (!player) return ""
  return [
    player.trackTitle || "",
    player.trackArtist || "",
    player.trackAlbum || "",
    player.trackArtUrl || ""
  ].join("\u001f")
}

// Browsers clear a track's metadata for a moment mid-skip before the next one
// arrives, so a change to a blank title is not the new track yet. A browser
// also has one player for all its tabs, and reports another tab's paused media
// while the skipping tab stops, so a player that was playing must be playing again.
function trackChanged(previousSignature, player, wasPlaying) {
  if (!player || !player.trackTitle) return false
  if (wasPlaying && !player.isPlaying) return false
  return trackSignature(player) !== String(previousSignature || "")
}

function labelFor(player) {"""

NEW_JS_R0 = r"""}

function labelFor(player) {"""

# --- Service.qml replacements ---
OLD_QML_0 = r"""  function scheduleOsd(actionLabel, iconName, player, waitForTrackChange, beforeTrackSignature, wasPlaying) {
    if (waitForTrackChange) {
      pendingTrackOsd = {
        actionLabel: actionLabel,
        iconName: iconName,
        player: player,
        playerKey: playerKey(player),
        before: beforeTrackSignature,
        wasPlaying: wasPlaying,
        attempts: 0
      }
      trackOsdTimer.restart()
    } else {
      Qt.callLater(function() { root.showOsd(actionLabel, iconName, player) })
    }
  }

  function flushPendingTrackOsd(force) {
    var pending = pendingTrackOsd
    if (!pending) return

    var player = playerForKey(pending.playerKey) || pending.player
    if (force || MediaModel.trackChanged(pending.before, player, pending.wasPlaying) || pending.attempts >= 10) {
      pendingTrackOsd = null
      trackOsdTimer.stop()
      root.showOsd(pending.actionLabel, pending.iconName, player)
      return
    }

    pending.attempts = pending.attempts + 1
    pendingTrackOsd = pending
    trackOsdTimer.restart()
  }"""

NEW_QML_0 = r"""  // Shows the track a skip lands on, then keeps following the player for a while: quick skips
  // in a row land one track at a time. A skip that changed nothing by the time it expires,
  // like the last track of a queue, still gets its OSD.
  function checkPendingTrackOsd(expired) {
    var skip = pendingTrackOsd
    if (!skip) return

    if (MediaModel.skipLanded(skip, skip.player) || (expired && !skip.shown)) {
      showOsd(skip.actionLabel, skip.iconName, skip.player)
      skip.message = osdMessage(skip.player, "")
      skip.shown = true
      trackOsdTimeout.restart()
    } else if (expired) {
      pendingTrackOsd = null
    }
  }"""

OLD_QML_1 = r"""    }

    if (showFeedback !== false) Qt.callLater(function() {
      root.showOsd(I18n.t("media.source"), "media-source", next)
    })"""

NEW_QML_1 = r"""    }

    // A skip still landing on the old source must not cover the new one's OSD.
    pendingTrackOsd = null
    if (showFeedback !== false) Qt.callLater(function() {
      root.showOsd(I18n.t("media.source"), "media-source", next)
    })"""

OLD_QML_2 = r"""    var beforeTrackSignature = trackSignature(player)
    var wasPlaying = !!(player && player.isPlaying)"""

NEW_QML_2 = r"""    var before = { player: player, message: osdMessage(player, ""), wasPlaying: !!(player && player.isPlaying), shown: false }"""

OLD_QML_3 = r"""    if (handled && key) preferredPlayerKey = key
    if (showFeedback !== false)
      scheduleOsd(actionLabel, iconName, player, handled && (action === "next" || action === "previous"), beforeTrackSignature, wasPlaying)
    return handled
  }"""

NEW_QML_3 = r"""    if (handled && key) preferredPlayerKey = key
    if (showFeedback === false) return handled

    // A skip pressed while an earlier one is still landing reads the player mid-skip, and the
    // player can refuse it, so it joins the earlier one and keeps what that one knew.
    var skip = action === "next" || action === "previous"
    var earlier = pendingTrackOsd && pendingTrackOsd.player === player ? pendingTrackOsd : null
    if (skip && (handled || earlier)) {
      var pending = earlier || before
      pending.actionLabel = actionLabel
      pending.iconName = iconName
      pendingTrackOsd = pending
      trackOsdTimeout.restart()
    } else {
      // Any other action ends the skip: a pause would leave it waiting on a player to play.
      pendingTrackOsd = null
      Qt.callLater(function() { root.showOsd(actionLabel, iconName, player) })
    }
    return handled
  }"""

OLD_QML_4 = r"""  }

  Timer {
    id: trackOsdTimer
    interval: 120
    repeat: false
    onTriggered: root.flushPendingTrackOsd(false)
  }

  PwObjectTracker { objects: root.playbackStreams }"""

NEW_QML_4 = r"""  }

  // A skip OSD waits on its player's own changes. A browser sends a track's title, artist
  // and playing state apart, title first, so a burst of them is read once it settles.
  Connections {
    target: root.pendingTrackOsd ? root.pendingTrackOsd.player : null
    enabled: trackOsdTimeout.running
    function onTrackTitleChanged() { trackOsdSettle.restart() }
    function onTrackArtistChanged() { trackOsdSettle.restart() }
    function onIsPlayingChanged() { trackOsdSettle.restart() }
  }

  Timer {
    id: trackOsdSettle
    interval: 40
    onTriggered: root.checkPendingTrackOsd(!trackOsdTimeout.running)
  }

  Timer {
    id: trackOsdTimeout
    interval: 1200
    // Let a metadata burst that started before expiry settle first.
    onTriggered: if (!trackOsdSettle.running) root.checkPendingTrackOsd(true)
  }

  PwObjectTracker { objects: root.playbackStreams }"""

# --- Service.qml removals ---
OLD_QML_R0 = r"""  function osdMessage(player, fallback) {
    return MediaModel.osdMessage(player, fallback)
  }

  function trackSignature(player) {
    return MediaModel.trackSignature(player)
  }

  function showOsd(actionLabel, iconName, player) {"""

NEW_QML_R0 = r"""  function osdMessage(player, fallback) {
    return MediaModel.osdMessage(player, fallback)
  }

  function showOsd(actionLabel, iconName, player) {"""

JS_PAIRS = [
    (OLD_JS_0, NEW_JS_0, "skipLanded replaces trackChanged"),
    (OLD_JS_1, NEW_JS_1, "exports drop trackSignature/trackChanged, add skipLanded"),
]
JS_REMOVALS = [
    (OLD_JS_R0, NEW_JS_R0, "remove trackSignature and trackChanged"),
]
QML_PAIRS = [
    (OLD_QML_0, NEW_QML_0, "scheduleOsd/flushPendingTrackOsd become checkPendingTrackOsd"),
    (OLD_QML_1, NEW_QML_1, "source switch clears a landing skip"),
    (OLD_QML_2, NEW_QML_2, "runAction records the shown message, not a signature"),
    (OLD_QML_3, NEW_QML_3, "runAction joins an earlier landing skip"),
    (OLD_QML_4, NEW_QML_4, "poll timer becomes settle/timeout timers on player signals"),
]
QML_REMOVALS = [
    (OLD_QML_R0, NEW_QML_R0, "remove trackSignature wrapper"),
]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".media-skip-osd.189.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def _apply(path, rel, pairs, removals):
    try:
        with open(path, encoding="utf-8") as f:
            raw = f.read()
    except FileNotFoundError:
        _die("%s not found in fork output" % path)
    applied = 0
    out = raw
    # Bottom-to-top: no replacement disturbs a later anchor.
    for old, new, label in reversed(pairs):
        if new in out:
            if out.count(new) != 1:
                _die("%s: new block occurs %d times, want exactly 1 (%s)" % (path, out.count(new), label))
            continue
        if out.count(old) != 1:
            _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (path, out.count(old), label))
        out = out.replace(old, new, 1)
        applied += 1
        print("patched: %s %s" % (rel, label))
    for old, new, label in removals:
        if old not in out:
            continue
        if out.count(old) != 1:
            _die("%s: removal anchor occurs %d times, want exactly 1 (%s)" % (path, out.count(old), label))
        out = out.replace(old, new, 1)
        applied += 1
        print("patched: %s %s" % (rel, label))
    if applied:
        _atomic_write(path, out)
    else:
        print("%s already present, skipping" % rel)
    return out


js_out = _apply(js, "shell/plugins/services/media/MediaModel.js", JS_PAIRS, JS_REMOVALS)
qml_out = _apply(qml, "shell/plugins/services/media/Service.qml", QML_PAIRS, QML_REMOVALS)

# Validation markers: the new code is present exactly once, the old
# pre-#21837 forms are gone.
_markers = [
    (js_out, "function skipLanded(skip, player) {", 1),
    (js_out, "skipLanded: skipLanded,", 1),
    (js_out, "trackSignature", 0),
    (js_out, "trackChanged", 0),
    (qml_out, "function checkPendingTrackOsd(expired) {", 1),
    (qml_out, "id: trackOsdSettle", 1),
    (qml_out, "id: trackOsdTimeout", 1),
    (qml_out, 'var before = { player: player, message: osdMessage(player, ""), wasPlaying: !!(player && player.isPlaying), shown: false }', 1),
    (qml_out, "// A skip still landing on the old source must not cover the new one's OSD.", 1),
    (qml_out, "function scheduleOsd(", 0),
    (qml_out, "function flushPendingTrackOsd(", 0),
    (qml_out, "function trackSignature(player)", 0),
    (qml_out, "trackOsdTimer", 0),
    (qml_out, "trackChanged", 0),
    (qml_out, "beforeTrackSignature", 0),
]
for _text, _marker, _want in _markers:
    if _text.count(_marker) != _want:
        _die("validation marker %r occurs %d times, want %d" % (_marker, _text.count(_marker), _want))
