#!/usr/bin/env python3
"""Unit 231 block15: Upstream #24570 — resolve volume key target at call time.

Updates AudioNodesModel.js, Commons/PulseAudio.qml, panels/audio/Panel.qml,
and services/media/Service.qml so volume keys use the strict server-confirmed
defaultSink while the panel keeps displaySink across refresh windows.
Preserves AirPods #24676 (defaultPort now tracks displaySink, preventing
teardown on microphone changes).
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#24570), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#24570)")


patch_file(
    "shell/Commons/AudioNodesModel.js",
    [
        (
            """if (typeof module !== "undefined") {
  module.exports = {
    isShellLevelMeter: isShellLevelMeter,
    parsePlatformAudio: parsePlatformAudio,
    platformHidesNode: platformHidesNode,
    parseWpctlVolume: parseWpctlVolume,
    parseSinkPorts: parseSinkPorts
  }
}""",
            """function parseDefaultSinkName(text) {
  var data = null
  try {
    data = JSON.parse(String(text || ""))
  } catch (e) {
    return ""
  }
  if (!data || typeof data !== "object" || Array.isArray(data)) return ""
  var name = data.default_sink_name
  return typeof name === "string" ? name : ""
}

// A live server default can disagree with a still-valid cached node. A missing
// match must not send a volume change back to the previous output.
function defaultSinkFor(nodes, name) {
  if (!name) return null
  var list = nodes || []
  for (var i = 0; i < list.length; i++) {
    var node = list[i]
    if (node && node.isSink && !node.isStream && node.name === name) return node
  }
  return null
}

// The script resolves DSP sinks through to their physical output. Keep these
// prefixes in step with bin/hexciri-audio-output-sink, which reports an
// alsa_output.* or bluez_output.* sink as its own physical output and resolves
// anything else through the stream it feeds.
function pickVolumeTarget(sink) {
  if (!sink || !sink.audio) return null
  var name = String(sink.name)
  return name.indexOf("alsa_output.") === 0 || name.indexOf("bluez_output.") === 0 ? sink : null
}

if (typeof module !== "undefined") {
  module.exports = {
    isShellLevelMeter: isShellLevelMeter,
    parsePlatformAudio: parsePlatformAudio,
    platformHidesNode: platformHidesNode,
    parseWpctlVolume: parseWpctlVolume,
    parseSinkPorts: parseSinkPorts,
    parseDefaultSinkName: parseDefaultSinkName,
    defaultSinkFor: defaultSinkFor,
    pickVolumeTarget: pickVolumeTarget
  }
}""",
        ),
    ],
    "function parseDefaultSinkName(",
)

patch_file(
    "shell/Commons/PulseAudio.qml",
    [
        (
            """  readonly property var defaultSink: Pipewire.defaultAudioSink
  readonly property var defaultPort: portFor(defaultSink)
  property var ports: ({})
  property real subscribedAt: 0
  property int quickExits: 0""",
            """  // Only a server-confirmed node is safe to change. Keep the last output's
  // port on screen during a refresh so a mic switch leaves AirPods connected.
  readonly property var defaultSink: defaultSnapshot.inFlight || defaultSnapshot.stale ? null
    : Model.defaultSinkFor(Pipewire.nodes?.values, defaultSinkName)
  readonly property var defaultPort: portFor(displaySink)
  property var ports: ({})
  property string defaultSinkName: ""
  property real subscribedAt: 0
  property int quickExits: 0

  // The last output a fresh read resolved. The panel shows displaySink so a
  // refresh window or a default whose node is not tracked does not blank it;
  // the volume keys stay strict on defaultSink.
  property var resolvedSink: null
  onDefaultSinkChanged: if (defaultSink) resolvedSink = defaultSink
  readonly property var displaySink: defaultSink || resolvedSink || Pipewire.defaultAudioSink""",
        ),
        (
            """    onStarted: {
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
    }""",
            """    onStarted: {
      root.subscribedAt = Date.now()
      refresh.restart()
      root.refreshDefault()
      root.connected()
    }
    onExited: {
      refresh.stop()
      snapshot.running = false
      defaultSnapshot.running = false
      defaultSnapshot.stale = false
      root.defaultSinkName = ""
      defaultSnapshot.inFlight = false
      root.ports = {}
      root.quickExits = Date.now() - root.subscribedAt < 1000 ? root.quickExits + 1 : 0
      reconnect.interval = Math.min(60000, 2000 * Math.pow(2, Math.max(0, root.quickExits - 4)))
      reconnect.start()
    }
    stdout: SplitParser {
      onRead: function(line) {
        if (line.indexOf(" on source #") !== -1) root.sourceChanged()
        if (line.indexOf(" on sink #") !== -1 || line.indexOf(" on card #") !== -1) {
          refresh.restart()
          // A volume change emits a sink event too, so retry the default only
          // while the shell holds no verified target: an ordinary press spawns
          // nothing, and a default whose node is gone re-resolves once its
          // node appears.
          if (defaultSink === null) root.refreshDefault()
        }
        // Switching between existing outputs can emit only a server event.
        if (line.indexOf(" on server #") !== -1) root.refreshDefault()
      }
    }""",
        ),
        (
            """  Component.onCompleted: events.running = true
}""",
            """  // Start a fresh default read, coalescing a burst into one: an event during a
  // read marks it stale and it re-runs after the read exits. inFlight tracks
  // the read explicitly, so the retry cannot depend on Process.running, which
  // still reads true while a process signals its exit, and stale cannot latch.
  function refreshDefault() {
    if (!events.running) return
    if (defaultSnapshot.inFlight) {
      defaultSnapshot.stale = true
      return
    }
    defaultSnapshot.inFlight = true
    defaultSnapshot.stale = false
    defaultSnapshot.running = true
  }

  Process {
    id: defaultSnapshot
    property bool stale: false
    property bool inFlight: false
    command: ["pactl", "--format=json", "info"]
    environment: ({ LC_ALL: "C" })
    stdout: StdioCollector { id: defaultSnapshotOutput }
    onExited: function(exitCode) {
      if (defaultSnapshot.stale) Qt.callLater(root.refreshDefault)
      else root.defaultSinkName = exitCode === 0 && events.running ? Model.parseDefaultSinkName(defaultSnapshotOutput.text) : ""
      defaultSnapshot.inFlight = false
    }
  }

  Component.onCompleted: events.running = true
}""",
        ),
    ],
    "id: defaultSnapshot",
)

patch_file(
    "shell/plugins/panels/audio/Panel.qml",
    [
        (
            "  readonly property var sink: Pipewire.defaultAudioSink",
            """  // Display state only: the last output a fresh read resolved, kept across
  // refresh windows. The volume keys read the strict PulseAudio.defaultSink.
  readonly property var sink: PulseAudio.displaySink""",
        ),
        (
            "  onSinkChanged: resolveVolumeSink()",
            """  onSinkChanged: {
    volumeSinkName = ""
    resolveVolumeSink()
  }""",
        ),
        (
            """  readonly property bool hasOutput: !!(volumeSink && volumeSink.audio)
  readonly property bool hasInput: !!(source && source.audio) || (inputViaWpctl && UntypedInput.known)
  readonly property bool anyAudible: (hasOutput && !outputMuted) || (hasInput && !inputMuted)
  readonly property string toggleHint: anyAudible ? Commons.I18n.t("audio.mute") : Commons.I18n.t("audio.unmute")""",
            """  readonly property bool hasOutput: !!(volumeSink && volumeSink.audio)
  // A DSP can change physical outputs without changing its own name.
  readonly property bool resolvingVolumeSink: volumeSinkResolveTimer.running || volumeSinkProc.running || volumeSinkRequest !== volumeSinkGeneration
  // Writes wait out a DSP lookup because the physical output can change under an
  // unchanged DSP name. When the DSP is its own resolved output there is nothing
  // else to protect, and waiting would switch a usable output off on every graph
  // change so the master switch would offer "Unmute" and open a muted mic.
  readonly property bool canChangeOutput: hasOutput && !!PulseAudio.defaultSink && volumeSinkName === volumeSink.name
    && (!resolvingVolumeSink || volumeSinkName === PulseAudio.defaultSink.name)
  readonly property bool hasInput: !!(source && source.audio) || (inputViaWpctl && UntypedInput.known)
  // The switch and its hint must agree on whether a click will unmute the microphone.
  readonly property bool heroSwitchMutes: (canChangeOutput && !outputMuted) || (hasInput && !inputMuted)
  readonly property string toggleHint: heroSwitchMutes ? Commons.I18n.t("audio.mute") : Commons.I18n.t("audio.unmute")""",
        ),
        (
            """  function setOutputVolume(v) {
    if (!volumeSink || !volumeSink.audio) return outputVolume""",
            """  function setOutputVolume(v) {
    if (!canChangeOutput) return outputVolume""",
        ),
        (
            """  function toggleOutputMute() {
    if (volumeSink && volumeSink.audio) volumeSink.audio.muted = !volumeSink.audio.muted
  }""",
            """  function toggleOutputMute() {
    if (canChangeOutput) volumeSink.audio.muted = !volumeSink.audio.muted
  }""",
        ),
        (
            """  // The hero switch is the whole panel's on/off, so it carries both channels
  // at once. It reads as on while anything is still audible, which keeps
  // muting a single channel from the row below flipping the master switch.
  function toggleAllMuted() {
    var mute = anyAudible
    if (hasOutput) volumeSink.audio.muted = mute""",
            """  // Only change channels whose current target is known.
  function toggleAllMuted() {
    var mute = heroSwitchMutes
    if (canChangeOutput) volumeSink.audio.muted = mute""",
        ),
        (
            """    onWheelMoved: function(delta) {
      if (!root.hasOutput) return""",
            """    onWheelMoved: function(delta) {
      if (!root.canChangeOutput) return""",
        ),
        (
            """            // Compact on/off switch on the trailing edge of the hero, and the
            // header's only cursor target. Checked means something is still
            // audible, so muting everything reads as switching audio off.
            ToggleSwitch {
              id: powerSwitch
              checked: root.anyAudible""",
            """            ToggleSwitch {
              id: powerSwitch
              checked: root.heroSwitchMutes""",
        ),
    ],
    "readonly property bool canChangeOutput:",
)

patch_file(
    "shell/plugins/services/media/Service.qml",
    [
        (
            """import "MediaModel.js" as MediaModel
import qs.Commons""",
            """import "MediaModel.js" as MediaModel
import "../../../Commons/AudioNodesModel.js" as Model
import qs.Commons""",
        ),
        (
            """  // ------------------------------------------------------------- volume keys
  //
  // The volume keys arrive as global shortcuts and change the volume here,
  // with no process per press, stepping, clamping, unmuting and debouncing the
  // way hexciri-audio-output-volume does, so either path lands on the same
  // volume and OSD. That script resolves a DSP sink through to the physical
  // sink it feeds on every press, from the live routing. An ALSA or Bluetooth
  // sink is its own physical sink, so keys act here; any other default sink
  // (such as a DSP filter-chain) falls back to the script.
  readonly property var defaultSink: Pipewire.defaultAudioSink
  readonly property var volumeSink: defaultSink && (String(defaultSink.name).indexOf("alsa_output.") === 0 || String(defaultSink.name).indexOf("bluez_output.") === 0) ? defaultSink : null
  property double lastMuteToggle: 0

  // Returns false when the default sink is not one to control here, so the
  // caller falls back to the script.
  function handleVolumeKey(action) {
    var audio = volumeSink && volumeSink.audio
    if (!audio) return false

    var percent = audio.volume * 100
    var step = MediaModel.volumeKeyStep(action, percent, audio.muted)
    if (!step) return false

    if (action === "mute-toggle") {
      var now = Date.now()
      if (MediaModel.muteBounced(lastMuteToggle, volumeSink.name, now)) return true
      lastMuteToggle = { sink: volumeSink.name, at: now }
      audio.muted = step.muted""",
            """  // ------------------------------------------------------------- volume keys
  // Strict volume target (#24541): null while a fresh read is in flight, or
  // when the fresh default names no tracked node, so the press falls back to
  // the script that resolves the server default at call time.
  readonly property var defaultSink: PulseAudio.defaultSink
  property double lastMuteToggle: 0

  // Return false for the script to resolve a DSP or unavailable output.
  function handleVolumeKey(action) {
    var target = Model.pickVolumeTarget(defaultSink)
    var audio = target && target.audio
    if (!audio) return false

    var percent = audio.volume * 100
    var step = MediaModel.volumeKeyStep(action, percent, audio.muted)
    if (!step) return false

    if (action === "mute-toggle") {
      var now = Date.now()
      if (MediaModel.muteBounced(lastMuteToggle, target.name, now)) return true
      lastMuteToggle = { sink: target.name, at: now }
      audio.muted = step.muted""",
        ),
    ],
    "Model.pickVolumeTarget(defaultSink)",
)
