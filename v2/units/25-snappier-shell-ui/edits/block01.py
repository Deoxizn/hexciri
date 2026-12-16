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
    print("patched: %s" % label)


MODEL = "shell/plugins/panels/audio/Model.js"
PANEL = "shell/plugins/panels/audio/Panel.qml"

# Upstream #23293: WirePlumber exposes a Bluetooth headset microphone as an
# Audio/Source loopback stream with bluez5.loopback set. Quickshell marks it a
# stream, so the input list used to drop the headset's own microphone.
edit(MODEL,
     """function nodeProps(node) {
  return node && node.ready && node.properties ? node.properties : {}
}
""",
     """function nodeProps(node) {
  return node && node.ready && node.properties ? node.properties : {}
}

// WirePlumber exposes a Bluetooth headset microphone as an Audio/Source
// loopback with bluez5.loopback set and stream.is-live. Quickshell marks that
// loopback as a stream, so candidateSources would drop it even though it is
// the headset's input.
function isBluetoothLoopbackSource(node) {
  if (!node) return false
  var mediaClass = String(node.type || "")
  if (mediaClass.indexOf("Audio/Source") === -1) return false
  var loopback = nodeProps(node)["bluez5.loopback"]
  return loopback === true || loopback === "true"
}

// Whether a node belongs in the audio panel's input list. Live Bluetooth
// loopbacks are Audio/Source streams and must stay listable; other streams
// are not devices.
function isSourceCandidate(node, sourceAvailability) {
  if (!node || node.isSink) return false
  if (node.isStream && !isBluetoothLoopbackSource(node)) return false
  return isAudioSource(node) || isUntypedSource(node, sourceAvailability)
}
""",
     "audio model recognizes a Bluetooth loopback input")

edit(MODEL,
     "    isAudioSource: isAudioSource,\n",
     "    isAudioSource: isAudioSource,\n    isBluetoothLoopbackSource: isBluetoothLoopbackSource,\n    isSourceCandidate: isSourceCandidate,\n",
     "audio model exports the input candidate check")

edit(PANEL,
     """      if (!n || n.isSink || n.isStream) continue
      if (!isAudioSource(n) && !Model.isUntypedSource(n, sourceAvailability)) continue
""",
     """      if (!Model.isSourceCandidate(n, sourceAvailability)) continue
""",
     "audio panel lists Bluetooth loopback inputs")

edit(PANEL,
     """  function isAudioSource(node) {
    return Model.isAudioSource(node)
  }

""",
     "",
     "audio panel drops its local isAudioSource")

print("Bluetooth loopback microphone: %d edits applied" % changed)
