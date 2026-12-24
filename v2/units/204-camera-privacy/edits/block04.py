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


edit('shell/plugins/osd/OsdModel.js',
     '''if (typeof module !== "undefined") {
  module.exports = {
    widestIcon: widestIcon,
    iconFor: iconFor,
    stateForShow: stateForShow
  }
}
''',
     '''// Maximum time an OSD may stay visible on the lock screen. Sticky (0 ms)
// payloads are rejected while locked so nothing lingers over the prompt.
var LOCK_MAX_DURATION_MS = 3000

function isLockProgressKey(key) {
  return key === "volume"
    || key === "volume-low"
    || key === "volume-medium"
    || key === "volume-high"
    || key === "volume-muted"
    || key === "volume-mute"
    || key === "muted"
    || key === "mute"
    || key === "brightness"
    || key === "display"
    || key === "keyboard"
}

function isLockStatusMessageKey(key) {
  return key === "microphone"
    || key === "mic"
    || key === "microphone-muted"
    || key === "microphone-off"
    || key === "mic-muted"
    || key === "mic-off"
    || key === "camera"
    || key === "webcam"
    || key === "camera-off"
    || key === "camera-muted"
    || key === "camera-disabled"
    || key === "touchpad"
    || key === "touch"
    || key === "touchscreen"
    || key === "power-profile-power-saver"
    || key === "power-profile-balanced"
    || key === "power-profile-performance"
}

function isLockIconOnlyKey(key) {
  return key === "volume"
    || key === "volume-low"
    || key === "volume-medium"
    || key === "volume-high"
    || key === "volume-muted"
    || key === "volume-mute"
    || key === "muted"
    || key === "mute"
    || key === "media"
    || key === "player"
    || key === "media-source"
    || key === "player-source"
    || key === "media-play"
    || key === "player-play"
    || key === "media-pause"
    || key === "player-pause"
    || key === "media-next"
    || key === "player-next"
    || key === "media-previous"
    || key === "player-previous"
}

// Sanitize an OSD state for display on the lock surface. Allowlists by
// `iconKey` (never by resolved glyph, since unknown keys pass through raw text)
// so hardware adjustments stay visible without leaking track titles, device
// names, app launches, or arbitrary messages. Returns null to suppress.
function lockState(state, fmt) {
  if (!state || state.duration <= 0) return null
  var key = String(state.iconKey || "").toLowerCase()
  var duration = Math.min(state.duration, LOCK_MAX_DURATION_MS)
  var number = typeof fmt === "function" ? fmt : function(v) { return String(v) }

  if (state.hasProgress) {
    if (!isLockProgressKey(key)) return null
    var maxValue = Math.max(1, state.maxValue)
    var value = clamp(state.value, 0, maxValue)
    var percent = Math.round(value * 100 / maxValue)
    return {
      iconKey: key,
      maxValue: maxValue,
      hasProgress: true,
      value: value,
      message: number(percent) + "%",
      icon: state.icon,
      duration: duration
    }
  }

  if (isLockStatusMessageKey(key)) {
    return {
      iconKey: key,
      maxValue: state.maxValue,
      hasProgress: false,
      value: 0,
      message: state.message,
      icon: state.icon,
      duration: duration
    }
  }

  if (isLockIconOnlyKey(key)) {
    return {
      iconKey: key,
      maxValue: state.maxValue,
      hasProgress: false,
      value: 0,
      message: "",
      icon: state.icon,
      duration: duration
    }
  }

  return null
}

if (typeof module !== "undefined") {
  module.exports = {
    LOCK_MAX_DURATION_MS: LOCK_MAX_DURATION_MS,
    widestIcon: widestIcon,
    iconFor: iconFor,
    stateForShow: stateForShow,
    lockState: lockState
  }
}
''',
     'OsdModel.js: lock-screen sanitizer and allowlist')

print("OsdModel lock state: %d edits applied" % changed)
