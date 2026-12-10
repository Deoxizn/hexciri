import os
import stat
import sys
import tempfile

fork = sys.argv[1]
js = fork + "/shell/plugins/services/media/MediaModel.js"
qml = fork + "/shell/plugins/services/media/Service.qml"

# Upstream #21832 (commit 2a8d4812b): a browser has one MPRIS player for
# all its tabs. While a skip is landing, the player can report a paused
# tab's title, which the OSD took for the next track. The OSD now waits
# for the skipped player to play again. Chromium single-player behavior
# applies to Brave Origin (Hexciri's browser) just as it does to Chrome.
# The pinned tree predates an intervening upstream change that added the
# blank-title guard to trackChanged, so the NEW text below folds that
# guard in: the result equals #21832's output, not the pinned text plus
# only the wasPlaying parameter.
OLD_JS_0 = r"""function trackChanged(previousSignature, player) {
  return trackSignature(player) !== String(previousSignature || "")
}
"""

NEW_JS_0 = r"""// Browsers clear a track's metadata for a moment mid-skip before the next one
// arrives, so a change to a blank title is not the new track yet. A browser
// also has one player for all its tabs, and reports another tab's paused media
// while the skipping tab stops, so a player that was playing must be playing again.
function trackChanged(previousSignature, player, wasPlaying) {
  if (!player || !player.trackTitle) return false
  if (wasPlaying && !player.isPlaying) return false
  return trackSignature(player) !== String(previousSignature || "")
}
"""

OLD_QML_0 = r"""  function scheduleOsd(actionLabel, iconName, player, waitForTrackChange, beforeTrackSignature) {"""

NEW_QML_0 = r"""  function scheduleOsd(actionLabel, iconName, player, waitForTrackChange, beforeTrackSignature, wasPlaying) {"""

OLD_QML_1 = r"""        before: beforeTrackSignature,
        attempts: 0"""

NEW_QML_1 = r"""        before: beforeTrackSignature,
        wasPlaying: wasPlaying,
        attempts: 0"""

OLD_QML_2 = r"""    if (force || MediaModel.trackChanged(pending.before, player) || pending.attempts >= 10) {"""

NEW_QML_2 = r"""    if (force || MediaModel.trackChanged(pending.before, player, pending.wasPlaying) || pending.attempts >= 10) {"""

OLD_QML_3 = r"""    var beforeTrackSignature = trackSignature(player)
"""

NEW_QML_3 = r"""    var beforeTrackSignature = trackSignature(player)
    var wasPlaying = !!(player && player.isPlaying)
"""

OLD_QML_4 = r"""      scheduleOsd(actionLabel, iconName, player, handled && (action === "next" || action === "previous"), beforeTrackSignature)
"""

NEW_QML_4 = r"""      scheduleOsd(actionLabel, iconName, player, handled && (action === "next" || action === "previous"), beforeTrackSignature, wasPlaying)
"""

JS_PAIRS = [(OLD_JS_0, NEW_JS_0, "trackChanged waits for the skipped player to play again")]
QML_PAIRS = [
    (OLD_QML_0, NEW_QML_0, "scheduleOsd takes wasPlaying"),
    (OLD_QML_1, NEW_QML_1, "pending skip records wasPlaying"),
    (OLD_QML_2, NEW_QML_2, "flushPendingTrackOsd passes wasPlaying"),
    (OLD_QML_3, NEW_QML_3, "runAction records wasPlaying"),
    (OLD_QML_4, NEW_QML_4, "runAction passes wasPlaying to scheduleOsd"),
]

# Idempotency: block01 (#21837) supersedes this block's output — it
# removes trackChanged/trackSignature entirely. Once block01 has
# applied, neither this block's OLD nor its NEW text exists in either
# file, so the pair loop below would die on a missing anchor. A
# re-run of the unit is a no-op in that state; block01's own re-run
# no-ops and validates the final state.
try:
    with open(js, encoding="utf-8") as _f:
        _js = _f.read()
    with open(qml, encoding="utf-8") as _f:
        _qml = _f.read()
except FileNotFoundError:
    pass
else:
    if "function skipLanded(skip, player) {" in _js and "function checkPendingTrackOsd(expired) {" in _qml:
        print("shell/plugins/services/media/MediaModel.js already present, skipping")
        print("shell/plugins/services/media/Service.qml already present, skipping")
        sys.exit(0)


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


def _apply(path, rel, pairs):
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
    if applied:
        _atomic_write(path, out)
    else:
        print("%s already present, skipping" % rel)
    return out


js_out = _apply(js, "shell/plugins/services/media/MediaModel.js", JS_PAIRS)
qml_out = _apply(qml, "shell/plugins/services/media/Service.qml", QML_PAIRS)

# Validation markers: the new code is present exactly once, the old
# pre-#21832 forms are gone.
_markers = [
    (js_out, "function trackChanged(previousSignature, player, wasPlaying) {", 1),
    (js_out, "if (wasPlaying && !player.isPlaying) return false", 1),
    (js_out, "function trackChanged(previousSignature, player) {", 0),
    (qml_out, "wasPlaying: wasPlaying,", 1),
    (qml_out, "MediaModel.trackChanged(pending.before, player, pending.wasPlaying)", 1),
    (qml_out, "var wasPlaying = !!(player && player.isPlaying)", 1),
    (qml_out, "waitForTrackChange, beforeTrackSignature, wasPlaying) {", 1),
    (qml_out, '"previous"), beforeTrackSignature, wasPlaying)', 1),
    (qml_out, "waitForTrackChange, beforeTrackSignature) {", 0),
]
for _text, _marker, _want in _markers:
    if _text.count(_marker) != _want:
        _die("validation marker %r occurs %d times, want %d" % (_marker, _text.count(_marker), _want))
