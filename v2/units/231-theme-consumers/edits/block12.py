#!/usr/bin/env python3
"""Unit 231 block12: Upstream #24676 — AirPods listening modes and battery in the audio panel."""
import os
import sys
from pathlib import Path

fork = Path(sys.argv[1])

helper = fork / "bin/hexciri-audio-airpods"
helper_content = '''#!/usr/bin/python3

# hexciri:summary=Follow and set the listening mode of connected AirPods for the audio panel
# hexciri:group=audio
# hexciri:args=<bluetooth-address>
# hexciri:hidden=true

"""Speak the AirPods' own protocol (AAP) over L2CAP, as LibrePods documents it.

Prints a JSON line with the listening mode and battery levels whenever they
change, and sets the mode named on each line of stdin. Runs until stdin closes
or the AirPods disconnect.
"""

import json
import os
import select
import socket
import sys
import time

PSM = 0x1001
HANDSHAKE = bytes.fromhex("00000400010002000000000000000000")
# Enables Adaptive, which AirPods otherwise answer with another mode.
FEATURES = bytes.fromhex("040004004d00d700000000000000")
SUBSCRIBE = bytes.fromhex("040004000f00ffffffffff")

BATTERY = bytes.fromhex("040004000400")
LISTENING_MODE = bytes.fromhex("0400040009000d")

MODES = {"anc": 2, "transparency": 3, "adaptive": 4}
PARTS = {1: "single", 2: "right", 4: "left"}
DISCONNECTED = 4
# AirPods take up to two seconds to confirm a mode. Until then the one asked for
# stands; afterwards their own report does, so a refused mode does not stick.
SETTLE_SECONDS = 3


def parse(packet):
    """The state a packet carries, or {} for the many that carry none of ours."""
    if packet.startswith(LISTENING_MODE) and len(packet) > 7:
        return {"mode": next((name for name, value in MODES.items() if value == packet[7]), "")}
    if packet.startswith(BATTERY) and len(packet) > 6:
        # A count, then per part: id, 1, level, charging status, 1.
        parts = [packet[i:i + 5] for i in range(7, 7 + packet[6] * 5, 5)]
        return {"battery": {
            PARTS[part[0]]: part[2]
            for part in parts
            if len(part) == 5 and part[0] in PARTS and part[3] != DISCONNECTED
        }}
    return {}


def follow(sock):
    state = {}
    reported = ""
    settles = None
    while True:
        wait = None if settles is None else max(0, settles - time.monotonic())
        ready, _, _ = select.select([sock, sys.stdin], [], [], wait)
        update = {}
        if sock in ready:
            packet = sock.recv(4096)
            if not packet:
                return
            update = parse(packet)
            reported = update.get("mode", reported)
            if settles is not None:
                update.pop("mode", None)
        if sys.stdin in ready:
            names = os.read(sys.stdin.fileno(), 4096).decode().split()
            if not names:
                return
            if names[-1] in MODES:
                sock.send(LISTENING_MODE + bytes([MODES[names[-1]], 0, 0, 0]))
                update["mode"] = names[-1]
                settles = time.monotonic() + SETTLE_SECONDS
        elif settles is not None and time.monotonic() >= settles:
            update["mode"] = reported
            settles = None
        if update:
            state.update(update)
            print(json.dumps(state), flush=True)


def main():
    if len(sys.argv) != 2:
        sys.exit("Usage: hexciri-audio-airpods <bluetooth-address>")
    try:
        with socket.socket(socket.AF_BLUETOOTH, socket.SOCK_SEQPACKET, socket.BTPROTO_L2CAP) as sock:
            sock.settimeout(5)
            sock.connect((sys.argv[1], PSM))
            for packet in (HANDSHAKE, FEATURES, SUBSCRIBE):
                sock.send(packet)
            follow(sock)
    except OSError as error:
        sys.exit(f"AirPods: {error}")


if __name__ == "__main__":
    main()
'''
if not helper.exists() or helper.read_text(encoding="utf-8") != helper_content:
    helper.parent.mkdir(parents=True, exist_ok=True)
    helper.write_text(helper_content, encoding="utf-8")
    os.chmod(helper, 0o755)
    print("patched: bin/hexciri-audio-airpods (#24676)")
else:
    os.chmod(helper, 0o755)
    print("bin/hexciri-audio-airpods: already patched (#24676), skipping")


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#24676), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#24676)")


patch_file(
    "default/i18n/en/shell.json",
    [
        (
            '  "audio.input": "INPUT",\n',
            '  "audio.airpods.adaptive": "Adaptive",\n'
            '  "audio.airpods.adaptiveHint": "Adjusts to the noise around you",\n'
            '  "audio.airpods.anc": "Noiseless",\n'
            '  "audio.airpods.ancHint": "Blocks out the world around you",\n'
            '  "audio.airpods.left": "L %1",\n'
            '  "audio.airpods.right": "R %1",\n'
            '  "audio.airpods.transparency": "Transparent",\n'
            '  "audio.airpods.transparencyHint": "Lets you hear the world around you",\n'
            '  "audio.input": "INPUT",\n',
        ),
    ],
    '"audio.airpods.adaptive"',
)

patch_file(
    "shell/Commons/AudioNodesModel.js",
    [
        (
            "function parseSinkPorts(text) {\n",
            "// AirPods by Bluetooth product id, which holds when they are renamed.\n"
            "var airpodsModels = {\n"
            '  "0x2002": { earbuds: true },                  // AirPods\n'
            '  "0x200f": { earbuds: true },                  // AirPods 2\n'
            '  "0x2013": { earbuds: true },                  // AirPods 3\n'
            '  "0x2019": { earbuds: true },                  // AirPods 4\n'
            '  "0x201b": { earbuds: true, adaptive: true },  // AirPods 4 with noise cancelling\n'
            '  "0x200e": { earbuds: true },                  // AirPods Pro\n'
            '  "0x2014": { earbuds: true, adaptive: true },  // AirPods Pro 2\n'
            '  "0x2024": { earbuds: true, adaptive: true },  // AirPods Pro 2, USB-C\n'
            '  "0x2027": { earbuds: true, adaptive: true },  // AirPods Pro 3\n'
            '  "0x200a": {},                                 // AirPods Max\n'
            '  "0x201f": {}                                  // AirPods Max, USB-C\n'
            "}\n\n"
            "// The AirPods model a sink's properties describe, or null for anything else.\n"
            "function airpodsModel(props) {\n"
            '  if (!props || props["device.vendor.id"] !== "bluetooth:004c") return null\n'
            '  return airpodsModels[props["device.product.id"]] || null\n'
            "}\n\n"
            "function parseSinkPorts(text) {\n",
        ),
        (
            "      headphones: (headphones || speaker) ? headphones : undefined,\n",
            "      headphones: (headphones || speaker) ? headphones : undefined,\n"
            "      airpods: airpodsModel(sink.properties),\n",
        ),
    ],
    "var airpodsModels =",
)

patch_file(
    "shell/plugins/osd/OsdModel.js",
    [
        (
            '  if (port?.headphones && /^(volume|volume-(low|medium|high))$/.test(n)) return "󰋋"\n',
            '  if (port?.headphones && /^(volume|volume-(low|medium|high))$/.test(n)) return port.airpods?.earbuds ? "󱡏" : "󰋋"\n',
        ),
    ],
    "port.airpods?.earbuds",
)

patch_file(
    "shell/plugins/panels/audio/Model.js",
    [
        (
            "function sinkGlyph(node, port) {\n"
            '  if (!node) return "󰓃"\n'
            '  if (isHeadphones(node, port)) return "󰋋"\n',
            "function headphonesGlyph(port) {\n"
            '  return port?.airpods?.earbuds ? "󱡏" : "󰋋"\n'
            "}\n\n"
            "function sinkGlyph(node, port) {\n"
            '  if (!node) return "󰓃"\n'
            "  if (isHeadphones(node, port)) return headphonesGlyph(port)\n",
        ),
        (
            "function sourceGlyph(node) {\n"
            '  if (!node) return "󰍬"\n'
            "  var p = nodeProps(node)\n"
            "  var blob = String([\n"
            "    node.name, node.description, node.nickname,\n"
            '    p["device.icon-name"] || ""\n'
            '  ].join(" ")).toLowerCase()\n'
            '  if (blob.indexOf("headset") !== -1) return "󰋋"\n',
            "// port is the output port of the same device, which knows AirPods.\n"
            "function sourceGlyph(node, port) {\n"
            '  if (!node) return "󰍬"\n'
            "  var p = nodeProps(node)\n"
            "  var blob = String([\n"
            "    node.name, node.description, node.nickname,\n"
            '    p["device.icon-name"] || ""\n'
            '  ].join(" ")).toLowerCase()\n'
            '  if (port?.airpods || blob.indexOf("headset") !== -1) return headphonesGlyph(port)\n',
        ),
        (
            "    isHeadphones: isHeadphones,\n",
            "    isHeadphones: isHeadphones,\n"
            "    headphonesGlyph: headphonesGlyph,\n",
        ),
    ],
    "function headphonesGlyph(",
)

patch_file(
    "shell/plugins/panels/audio/Panel.qml",
    [
        (
            "  function adjustVolume(delta) {\n"
            '    if (focusSection === "output" && selectedIndex === -1) {\n'
            "      setOutputVolume(outputVolume + delta)\n"
            "      return\n"
            "    }\n",
            "  function adjustVolume(delta) {\n"
            '    if (focusSection === "output" && selectedIndex === -1) {\n'
            "      setOutputVolume(outputVolume + delta)\n"
            "      return\n"
            "    }\n"
            '    if (focusSection === "output" && sink && nodeFor(displayAudioSinks[selectedIndex]) === sink) {\n'
            "      stepListeningMode(delta > 0 ? 1 : -1)\n"
            "      return\n"
            "    }\n",
        ),
        (
            '    if (Model.isHeadphones(volumeSink, PulseAudio.portFor(volumeSink))) return "󰋋"\n',
            "    var port = PulseAudio.portFor(volumeSink)\n"
            "    if (v > 0 && Model.isHeadphones(volumeSink, port)) return Model.headphonesGlyph(port)\n",
        ),
        (
            "  function sourceGlyph(node) {\n"
            "    return Model.sourceGlyph(node)\n"
            "  }\n",
            "  function sourceGlyph(node) {\n"
            '    var device = nodeProps(node)["device.id"]\n'
            '    var output = device ? candidateSinks.find(s => nodeProps(s)["device.id"] === device) : null\n'
            "    return Model.sourceGlyph(node, PulseAudio.portFor(output))\n"
            "  }\n",
        ),
        (
            "  implicitWidth: button.implicitWidth\n",
            "  // ---- AirPods: listening modes and battery on the selected output's row ----\n\n"
            "  readonly property var airpods: PulseAudio.defaultPort?.airpods ?? null\n"
            '  readonly property string airpodsAddress: airpods ? String(nodeProps(sink)["api.bluez5.address"] || "") : ""\n'
            "  // What the AirPods last reported; empty while the panel is closed.\n"
            "  property var airpodsState: ({})\n"
            "  // Only models with listening modes report one. These two are plain booleans so\n"
            "  // a battery update does not rebuild the buttons under the pointer.\n"
            "  readonly property bool hasListeningModes: airpodsState.mode !== undefined\n"
            "  readonly property bool hasAdaptive: !!airpods?.adaptive\n"
            "  readonly property var listeningModes: !hasListeningModes ? [] : [\n"
            '    { id: "anc", label: Commons.I18n.t("audio.airpods.anc"), hint: Commons.I18n.t("audio.airpods.ancHint") },\n'
            '    { id: "adaptive", label: Commons.I18n.t("audio.airpods.adaptive"), hint: Commons.I18n.t("audio.airpods.adaptiveHint") },\n'
            '    { id: "transparency", label: Commons.I18n.t("audio.airpods.transparency"), hint: Commons.I18n.t("audio.airpods.transparencyHint") }\n'
            '  ].filter(mode => mode.id !== "adaptive" || hasAdaptive)\n\n'
            "  readonly property string airpodsBattery: {\n"
            "    var battery = airpodsState.battery || {}\n"
            '    function level(value) { return Commons.I18n.formatNumber(value) + "%" }\n'
            "    var parts = []\n"
            '    if (battery.left !== undefined) parts.push(Commons.I18n.t("audio.airpods.left").arg(level(battery.left)))\n'
            '    if (battery.right !== undefined) parts.push(Commons.I18n.t("audio.airpods.right").arg(level(battery.right)))\n'
            "    if (battery.single !== undefined) parts.push(level(battery.single))\n"
            '    return parts.join("  ")\n'
            "  }\n\n"
            "  function setListeningMode(mode) {\n"
            '    if (airpodsLink.object) airpodsLink.object.write(mode + "\\n")\n'
            "  }\n\n"
            "  function stepListeningMode(delta) {\n"
            "    var next = listeningModes.findIndex(mode => mode.id === airpodsState.mode) + delta\n"
            "    if (next >= 0 && next < listeningModes.length) setListeningMode(listeningModes[next].id)\n"
            "  }\n\n"
            "  // One connection to the selected AirPods, only while the panel is open.\n"
            "  Instantiator {\n"
            "    id: airpodsLink\n"
            '    model: root.opened && root.airpodsAddress !== "" ? [root.airpodsAddress] : []\n'
            "    onObjectRemoved: root.airpodsState = {}\n\n"
            "    delegate: Process {\n"
            "      required property string modelData\n"
            '      command: ["hexciri-audio-airpods", modelData]\n'
            "      running: true\n"
            "      stdinEnabled: true\n"
            "      stdout: SplitParser {\n"
            "        onRead: function(line) { try { root.airpodsState = JSON.parse(line) } catch (e) {} }\n"
            "      }\n"
            "      onExited: root.airpodsState = {}\n"
            "    }\n"
            "  }\n\n"
            "  implicitWidth: button.implicitWidth\n",
        ),
        (
            "    implicitHeight: sinkInner.implicitHeight + Style.spacing.xl\n\n"
            "    Row {\n"
            "      id: sinkInner\n"
            "      anchors.left: parent.left\n"
            "      anchors.right: parent.right\n"
            "      anchors.verticalCenter: parent.verticalCenter\n",
            "    implicitHeight: sinkInner.implicitHeight + Style.spacing.xl\n"
            "      + (modeRow.visible ? modeRow.implicitHeight + Style.spacing.md : 0)\n\n"
            "    Row {\n"
            "      id: sinkInner\n"
            "      anchors.left: parent.left\n"
            "      anchors.right: parent.right\n"
            "      anchors.top: parent.top\n"
            "      anchors.topMargin: Style.spacing.xl / 2\n",
        ),
        (
            "        font.bold: sinkRow.isActive\n"
            "        elide: Text.ElideRight\n"
            "        width: parent.width - Style.space(22) - Style.space(8)\n"
            "        anchors.verticalCenter: parent.verticalCenter\n"
            "      }\n"
            "    }\n\n"
            "    MouseArea {\n",
            "        font.bold: sinkRow.isActive\n"
            "        elide: Text.ElideRight\n"
            "        width: parent.width - Style.space(22) - Style.space(8)\n"
            "          - (battery.visible ? battery.implicitWidth + Style.space(8) : 0)\n"
            "        anchors.verticalCenter: parent.verticalCenter\n"
            "      }\n\n"
            "      Text {\n"
            "        id: battery\n"
            '        visible: sinkRow.isActive && text !== ""\n'
            "        textFormat: Text.PlainText\n"
            "        text: root.airpodsBattery\n"
            "        color: Qt.darker(root.bar.foreground, 1.4)\n"
            "        font.family: root.bar.fontFamily\n"
            "        font.pixelSize: Style.font.caption\n"
            "        font.bold: true\n"
            "        anchors.verticalCenter: parent.verticalCenter\n"
            "      }\n"
            "    }\n\n"
            "    MouseArea {\n",
        ),
        (
            "      onClicked: root.setDefaultSink(sinkRow.node)\n"
            "    }\n"
            "  }\n\n"
            "  // Input device row — sibling of SinkRow for the \"input\" section.\n",
            "      onClicked: root.setDefaultSink(sinkRow.node)\n"
            "    }\n\n"
            "    Row {\n"
            "      id: modeRow\n"
            "      visible: sinkRow.isActive && root.listeningModes.length > 0\n"
            "      anchors.left: parent.left\n"
            "      anchors.right: parent.right\n"
            "      anchors.bottom: parent.bottom\n"
            "      anchors.margins: Style.spacing.md\n"
            "      spacing: Style.spacing.sm\n\n"
            "      Repeater {\n"
            "        model: sinkRow.isActive ? root.listeningModes : []\n\n"
            "        Button {\n"
            "          required property var modelData\n"
            "          width: (modeRow.width - modeRow.spacing * (root.listeningModes.length - 1)) / root.listeningModes.length\n"
            "          text: modelData.label\n"
            "          tooltipText: modelData.hint\n"
            "          selected: modelData.id === root.airpodsState.mode\n"
            "          bordered: true\n"
            "          horizontalPadding: Style.spacing.sm\n"
            "          foreground: root.bar.foreground\n"
            "          fontFamily: root.bar.fontFamily\n"
            "          fontSize: Style.font.bodySmall\n"
            "          onClicked: root.setListeningMode(modelData.id)\n"
            "          onHovered: function(isHovered) {\n"
            "            if (!isHovered) return\n"
            "            root.cursorActive = true\n"
            '            root.focusSection = "output"\n'
            "            root.selectedIndex = sinkRow.rowIndex\n"
            "          }\n"
            "        }\n"
            "      }\n"
            "    }\n"
            "  }\n\n"
            "  // Input device row — sibling of SinkRow for the \"input\" section.\n",
        ),
    ],
    "id: airpodsLink",
)
