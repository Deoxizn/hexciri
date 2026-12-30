import sys

root = sys.argv[1]

# --- Model.js ---
fp = root + "/shell/plugins/panels/bluetooth/Model.js"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = '''function bluetoothSinkMatchesDevice(node, device) {
  if (!node || !node.isSink || node.isStream || !device) return false

  var address = normalizedAddress(device.address)
  var text = nodeText(node)
  if (address !== "" && normalizedAddress(text).indexOf(address) !== -1) return true

  // Keep the hardware-name-first audio match separate from the display label.
  var label = String(device.deviceName || device.name || "").trim().toLowerCase()
  return label !== "" && text.indexOf(label) !== -1
}
'''
new1 = '''function bluetoothSinkMatchesDevice(node, device, addressOnly) {
  if (!node || !node.isSink || node.isStream || !device) return false

  var address = normalizedAddress(device.address)
  var text = nodeText(node)
  var props = nodeProps(node)
  var explicit = props["api.bluez5.address"] || props["bluez5.address"]
  if (address && explicit) return normalizedAddress(explicit) === address
  var embedded = text.match(/(?:[0-9a-f]{2}[:_-]){5}[0-9a-f]{2}/)
  if (address && embedded) return normalizedAddress(embedded[0]) === address
  if (addressOnly) return false

  // Keep the hardware-name-first audio match separate from the display label.
  var label = String(device.deviceName || device.name || "").trim().toLowerCase()
  return label !== "" && text.indexOf(label) !== -1
}

// An exact address wins even if a name-only match appears earlier.
function bluetoothAudioSink(nodes, device) {
  var sinks = toArray(nodes)
  return sinks.find(function(node) { return bluetoothSinkMatchesDevice(node, device, true) })
    || sinks.find(function(node) { return bluetoothSinkMatchesDevice(node, device) }) || null
}
'''
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "function bluetoothAudioSink(nodes, device)" not in s:
        sys.exit("ERROR: bluetoothSinkMatchesDevice anchor not found")

old2 = "    bluetoothSinkMatchesDevice: bluetoothSinkMatchesDevice,\n"
new2 = "    bluetoothSinkMatchesDevice: bluetoothSinkMatchesDevice,\n    bluetoothAudioSink: bluetoothAudioSink,\n"
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "bluetoothAudioSink: bluetoothAudioSink" not in s:
        sys.exit("ERROR: bluetooth exports anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: bluetooth Model.js prefers exact address (#24839)")

# --- Panel.qml ---
fp = root + "/shell/plugins/panels/bluetooth/Panel.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old3 = '''  function audioSinks() {
    var sinks = []
    for (var i = 0; i < pipewireNodes.length; i++) {
      var node = pipewireNodes[i]
      if (node && node.isSink && !node.isStream) sinks.push(node)
    }
    return sinks
  }

  function bluetoothAudioSink(device) {
    var sinks = audioSinks()
    for (var i = 0; i < sinks.length; i++) {
      if (Model.bluetoothSinkMatchesDevice(sinks[i], device)) return sinks[i]
    }
    return null
  }

'''
if old3 in s:
    s = s.replace(old3, "", 1)
else:
    if "function audioSinks()" not in s:
        pass

old4 = "    var sink = bluetoothAudioSink(pendingAudioOutputDevice)\n"
new4 = "    var sink = Model.bluetoothAudioSink(pipewireNodes, pendingAudioOutputDevice)\n"
if old4 in s:
    s = s.replace(old4, new4, 1)
else:
    if "Model.bluetoothAudioSink(pipewireNodes" not in s:
        sys.exit("ERROR: Panel.qml bluetoothAudioSink call anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: bluetooth Panel.qml uses Model.bluetoothAudioSink (#24839)")
