#!/usr/bin/env python3
"""Unit 231 block11: Upstream prereqs for #24676 — PulseAudio.portFor + AudioNodesModel.parseSinkPorts.

Combines upstream commits fc1dfd30d, d7002288f, and b1f701195 adapted to Hexciri's
OsdState/no-rawProgressText OSD and unit-25 audio Model.js layout.
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

pulse_qml = fork / "shell/Commons/PulseAudio.qml"
pulse_content = """pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "AudioNodesModel.js" as Model

Singleton {
  id: root

  readonly property var defaultSink: Pipewire.defaultAudioSink
  readonly property var defaultPort: portFor(defaultSink)
  property var ports: ({})
  property real subscribedAt: 0
  property int quickExits: 0

  signal sourceChanged
  signal connected

  function portFor(node) {
    return node ? ports[node.name] : undefined
  }

  Process {
    id: events
    command: ["setpriv", "--pdeathsig", "TERM", "pactl", "subscribe"]
    environment: ({ LC_ALL: "C" })
    onStarted: {
      root.subscribedAt = Date.now()
      refresh.restart()
      root.connected()
    }
    onExited: {
      refresh.stop()
      snapshot.running = false
      root.ports = {}
      root.quickExits = Date.now() - root.subscribedAt < 1000 ? root.quickExits + 1 : 0
      reconnect.interval = Math.min(60000, 2000 * Math.pow(2, Math.max(0, root.quickExits - 4)))
      reconnect.start()
    }
    stdout: SplitParser {
      onRead: function(line) {
        if (line.indexOf(" on source #") !== -1) root.sourceChanged()
        if (line.indexOf(" on sink #") !== -1 || line.indexOf(" on card #") !== -1) refresh.restart()
      }
    }
  }

  Timer {
    id: reconnect
    onTriggered: events.running = true
  }

  // A route change and a volume adjustment can both emit a sink event.
  // Fold a burst of events into one read, including an event during a read.
  Timer {
    id: refresh
    interval: 150
    onTriggered: {
      if (snapshot.running) restart()
      else snapshot.running = true
    }
  }

  Process {
    id: snapshot
    command: ["pactl", "--format=json", "list", "sinks"]
    environment: ({ LC_ALL: "C" })
    stdout: StdioCollector { id: snapshotOutput }
    onExited: function(exitCode) {
      root.ports = exitCode === 0 && events.running ? Model.parseSinkPorts(snapshotOutput.text) : {}
    }
  }

  Component.onCompleted: events.running = true
}
"""
if not pulse_qml.exists() or pulse_qml.read_text(encoding="utf-8") != pulse_content:
    pulse_qml.write_text(pulse_content, encoding="utf-8")
    print("patched: shell/Commons/PulseAudio.qml (PulseAudio.portFor)")
else:
    print("shell/Commons/PulseAudio.qml: already patched, skipping")


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched, skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel}")


patch_file(
    "shell/Commons/qmldir",
    [
        (
            "singleton InputMethodState 1.0 InputMethodState.qml\n",
            "singleton InputMethodState 1.0 InputMethodState.qml\n"
            "singleton PulseAudio 1.0 PulseAudio.qml\n",
        ),
    ],
    "singleton PulseAudio 1.0 PulseAudio.qml",
)

patch_file(
    "shell/Commons/AudioNodesModel.js",
    [
        (
            'if (typeof module !== "undefined") {\n',
            "function parseSinkPorts(text) {\n"
            "  var ports = Object.create(null)\n"
            "  var sinks\n"
            "  try {\n"
            "    sinks = JSON.parse(text)\n"
            "  } catch (e) {\n"
            "    return ports\n"
            "  }\n"
            "  if (!Array.isArray(sinks)) return ports\n\n"
            "  for (var sink of sinks) {\n"
            '    if (!sink || typeof sink.name !== "string" || !sink.active_port || !Array.isArray(sink.ports)) continue\n'
            "    var port = sink.ports.find(function(candidate) { return candidate && candidate.name === sink.active_port })\n"
            "    if (!port) continue\n"
            '    var type = String(port.type || "").toLowerCase()\n'
            '    var name = String(port.name || "").toLowerCase()\n'
            '    var headphones = /headphone|headset/.test(type + " " + name)\n'
            '    var speaker = /speaker|line[- ]?out/.test(type + " " + name) || type === "line"\n'
            "    ports[sink.name] = {\n"
            "      headphones: (headphones || speaker) ? headphones : undefined,\n"
            '      label: sink.ports.length > 1 ? String(port.description || "") : ""\n'
            "    }\n"
            "  }\n"
            "  return ports\n"
            "}\n\n"
            'if (typeof module !== "undefined") {\n',
        ),
        (
            "    parseWpctlVolume: parseWpctlVolume\n",
            "    parseWpctlVolume: parseWpctlVolume,\n"
            "    parseSinkPorts: parseSinkPorts\n",
        ),
    ],
    "function parseSinkPorts(",
)

patch_file(
    "shell/Commons/UntypedInput.qml",
    [
        (
            "  // pactl subscribe is started again when it ends, unless it keeps ending at\n"
            "  // once (no pipewire-pulse), which would only respawn it forever.\n"
            "  property real subscribedAt: 0\n"
            "  property int quickExits: 0\n\n",
            "",
        ),
        (
            "    quickExits = 0\n"
            "    events.running = nodeId >= 0\n",
            "",
        ),
        (
            "  // The volume keys, the mute key and other apps change the node too. pactl\n"
            "  // translates its events, so they are read in the C locale.\n"
            "  Process {\n"
            "    id: events\n"
            '    command: ["pactl", "subscribe"]\n'
            '    environment: ({ LC_ALL: "C" })\n'
            "    onRunningChanged: if (running) root.subscribedAt = Date.now()\n"
            "    onExited: {\n"
            "      root.quickExits = Date.now() - root.subscribedAt < 1000 ? root.quickExits + 1 : 0\n"
            "      if (root.nodeId >= 0 && root.quickExits < 5) resubscribe.start()\n"
            "    }\n"
            "    stdout: SplitParser {\n"
            "      onRead: function(line) {\n"
            '        if (String(line).indexOf(" on source #") !== -1) root.refresh()\n'
            "      }\n"
            "    }\n"
            "  }\n\n"
            "  Timer {\n"
            "    id: resubscribe\n"
            "    interval: 2000\n"
            "    onTriggered: if (root.nodeId >= 0 && !events.running) {\n"
            "      events.running = true\n"
            "      root.refresh()\n"
            "    }\n"
            "  }\n\n"
            "  Component.onDestruction: {\n"
            "    resubscribe.stop()\n"
            "    events.running = false\n"
            "  }\n",
            "  Connections {\n"
            "    target: PulseAudio\n"
            "    enabled: root.active\n"
            "    function onSourceChanged() { root.refresh() }\n"
            "    function onConnected() { root.refresh() }\n"
            "  }\n",
        ),
    ],
    "target: PulseAudio",
)

patch_file(
    "shell/plugins/osd/OsdModel.js",
    [
        (
            "function iconFor(name, percent) {\n"
            '  var n = String(name || "").toLowerCase()\n'
            '  if (n === "volume-muted" || n === "volume-mute" || n === "muted" || n === "mute") return ""\n',
            "function iconFor(name, percent, port) {\n"
            '  var n = String(name || "").toLowerCase()\n'
            '  if (n === "volume-muted" || n === "volume-mute" || n === "muted" || n === "mute") return ""\n'
            '  if (port?.headphones && /^(volume|volume-(low|medium|high))$/.test(n)) return "󰋋"\n',
        ),
        (
            "function stateForShow(iconName, rawMessage, rawValue, rawMax, rawDuration, fmt) {\n",
            "function stateForShow(iconName, rawMessage, rawValue, rawMax, rawDuration, fmt, port) {\n",
        ),
        (
            "    icon: iconFor(iconName, percent),\n",
            "    icon: iconFor(iconName, percent, hasProgress ? port : undefined),\n",
        ),
    ],
    "function iconFor(name, percent, port)",
)

patch_file(
    "shell/plugins/osd/Osd.qml",
    [
        (
            "  function show(iconName, rawMessage, rawValue, rawMax, rawDuration) {\n"
            "    var next = OsdModel.stateForShow(iconName, rawMessage, rawValue, rawMax, rawDuration, Commons.I18n.formatNumber)\n",
            "  function show(iconName, rawMessage, rawValue, rawMax, rawDuration, audioSink) {\n"
            "    var port = audioSink ? PulseAudio.ports[audioSink] : PulseAudio.defaultPort\n"
            "    var next = OsdModel.stateForShow(iconName, rawMessage, rawValue, rawMax, rawDuration, Commons.I18n.formatNumber, port)\n",
        ),
        (
            '      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.duration === undefined ? "1200" : String(p.duration))\n',
            '      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.duration === undefined ? "1200" : String(p.duration), p.audioSink)\n',
        ),
    ],
    "PulseAudio.ports[audioSink]",
)

patch_file(
    "shell/plugins/panels/audio/Model.js",
    [
        (
            "function isHeadphones(node) {\n",
            "function sinkLabel(node, port, tr) {\n"
            "  var label = nodeLabel(node, tr)\n"
            '  if (port && port.label && label.toLowerCase().indexOf(port.label.toLowerCase()) === -1) return label + " · " + port.label\n'
            "  return label\n"
            "}\n\n"
            "function isHeadphones(node, port) {\n"
            "  if (port && port.headphones !== undefined) return port.headphones\n",
        ),
        (
            "function sinkGlyph(node) {\n"
            '  if (!node) return "󰓃"\n'
            '  if (isHeadphones(node)) return "󰋋"\n',
            "function sinkGlyph(node, port) {\n"
            '  if (!node) return "󰓃"\n'
            '  if (isHeadphones(node, port)) return "󰋋"\n',
        ),
        (
            "    isHeadphones: isHeadphones,\n",
            "    sinkLabel: sinkLabel,\n"
            "    isHeadphones: isHeadphones,\n",
        ),
    ],
    "function sinkLabel(",
)

patch_file(
    "shell/plugins/panels/audio/Panel.qml",
    [
        (
            '    if (!sink || !sink.audio) return ""\n'
            '    if (isHeadphones(sink)) return "󰋋"\n'
            '    if (outputMuted) return ""\n',
            '    if (!volumeSink || !volumeSink.audio || outputMuted) return ""\n'
            '    if (Model.isHeadphones(volumeSink, PulseAudio.portFor(volumeSink))) return "󰋋"\n',
        ),
        (
            "  function isHeadphones(node) {\n"
            "    return Model.isHeadphones(node)\n"
            "  }\n\n"
            "  function sinkGlyph(node) {\n"
            "    return Model.sinkGlyph(node)\n"
            "  }\n",
            "  function sinkLabel(node) {\n"
            "    return Model.sinkLabel(node, PulseAudio.portFor(node), Commons.I18n.t)\n"
            "  }\n\n"
            "  function sinkGlyph(node) {\n"
            "    return Model.sinkGlyph(node, PulseAudio.portFor(node))\n"
            "  }\n",
        ),
        (
            "        text: root.nodeLabel(sinkRow.node)\n",
            "        text: root.sinkLabel(sinkRow.node)\n",
        ),
    ],
    "PulseAudio.portFor(volumeSink)",
)

patch_file(
    "bin/hexciri-audio-output-volume",
    [
        (
            'hexciri-osd -i "$icon" -p "${percent:-0}"\n',
            'hexciri-osd -i "$icon" -p "${percent:-0}" --audio-sink "$sink"\n',
        ),
    ],
    '--audio-sink "$sink"',
)

patch_file(
    "bin/hexciri-osd",
    [
        (
            "# omarchy:args=[-i|--icon <icon>] [-m|--message <text>] [-p|--progress <0-100>] [-d|--duration <ms>]\n",
            "# omarchy:args=[-i|--icon <icon>] [-m|--message <text>] [-p|--progress <0-100>] [-d|--duration <ms>] [--audio-sink <name>]\n",
        ),
        (
            'duration=""\n',
            'duration=""\naudio_sink=""\n',
        ),
        (
            '    -d|--duration) duration="${2:-}"; shift 2 ;;\n',
            '    -d|--duration) duration="${2:-}"; shift 2 ;;\n'
            '    --audio-sink) audio_sink="${2:-}"; shift 2 ;;\n',
        ),
        (
            '  --arg duration "$duration" \\\n'
            "  '{icon:$icon,message:$message,value:$value,progressText:$progressText,max:$max,duration:$duration}')\n",
            '  --arg duration "$duration" \\\n'
            '  --arg audioSink "$audio_sink" \\\n'
            "  '{icon:$icon,message:$message,value:$value,progressText:$progressText,max:$max,duration:$duration,audioSink:$audioSink}')\n",
        ),
    ],
    "--audio-sink",
)
