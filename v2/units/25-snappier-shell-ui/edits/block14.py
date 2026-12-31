#!/usr/bin/env python3
"""Unit 25 block14: Upstream #26028 — keep the microphone idle when opening Audio."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

m = fork / "shell/plugins/panels/audio/Model.js"
m_raw = m.read_text(encoding="utf-8")
if "function inputCaptureLinks(" not in m_raw:
    old_anchor = 'if (typeof module !== "undefined") {\n'
    new_fns = '''function sameNode(a, b) {
  if (!a || !b) return false
  if (a === b) return true
  return a.id !== undefined && a.id !== null && a.id === b.id
}

// Links carrying audio out of the selected input to another client, leaving out
// the shell's own peak monitor and any platform-hidden processing nodes so the
// meter neither wakes an idle microphone nor keeps itself eligible after the
// recording client disconnects.
function inputCaptureLinks(source, links, ignoreTarget) {
  if (!source || !links || !links.length) return []
  var out = []
  for (var i = 0; i < links.length; i++) {
    var link = links[i]
    if (!link || !link.source || !link.target) continue
    if (!sameNode(link.source, source) || sameNode(link.target, source)) continue
    if (typeof ignoreTarget === "function" && ignoreTarget(link.target)) continue
    out.push(link)
  }
  return out
}

function hasActiveLink(links, activeState) {
  return (links || []).some(link => link && link.state === activeState)
}

'''
    if m_raw.count(old_anchor) != 1:
        raise SystemExit(f"audio/Model.js: expected 1 match for module.exports guard, got {m_raw.count(old_anchor)}")
    m_raw = m_raw.replace(old_anchor, new_fns + old_anchor, 1)

    old_exp = "    isActiveSink: isActiveSink\n"
    new_exp = (
        "    isActiveSink: isActiveSink,\n"
        "    inputCaptureLinks: inputCaptureLinks,\n"
        "    hasActiveLink: hasActiveLink\n"
    )
    if m_raw.count(old_exp) != 1:
        raise SystemExit(f"audio/Model.js: expected 1 match for isActiveSink export, got {m_raw.count(old_exp)}")
    m_raw = m_raw.replace(old_exp, new_exp, 1)
    m.write_text(m_raw, encoding="utf-8")
    print("patched: shell/plugins/panels/audio/Model.js (#26028)")
else:
    print("shell/plugins/panels/audio/Model.js: already patched (#26028), skipping")

p = fork / "shell/plugins/panels/audio/Panel.qml"
p_raw = p.read_text(encoding="utf-8")
if "Model.inputCaptureLinks(" not in p_raw:
    pairs = [
        (
            "  readonly property bool inputLevelShown: !!inputPeakNode\n",
            "  // Only meter the selected input while another client is actively capturing\n"
            "  // from it: opening PwNodePeakMonitor on an idle microphone forces single-device\n"
            "  // USB/Bluetooth headsets into call mode and disturbs playback.\n"
            "  readonly property var inputCaptureLinks: root.opened && !!inputPeakNode\n"
            "    ? Model.inputCaptureLinks(\n"
            "        inputPeakNode,\n"
            "        Pipewire.links?.values,\n"
            "        function(node) { return AudioNodes.isShellLevelMeter(node.name) || root.platformHides(node) }\n"
            "      )\n"
            "    : []\n"
            "  readonly property bool inputLevelShown: Model.hasActiveLink(inputCaptureLinks, PwLinkState.Active)\n",
        ),
        (
            "  PwObjectTracker { objects: root.audioStreams }\n\n"
            "  PwNodePeakMonitor {\n"
            "    id: inputPeakMonitor\n"
            "    node: root.inputPeakNode\n"
            "    enabled: root.opened && !!root.inputPeakNode\n"
            "  }\n",
            "  PwObjectTracker { objects: root.audioStreams }\n"
            "  PwObjectTracker { objects: root.inputCaptureLinks }\n\n"
            "  PwNodePeakMonitor {\n"
            "    id: inputPeakMonitor\n"
            "    node: root.inputLevelShown ? root.inputPeakNode : null\n"
            "    enabled: root.inputLevelShown\n"
            "  }\n",
        ),
    ]
    for old, new in pairs:
        if p_raw.count(old) != 1:
            raise SystemExit(f"audio/Panel.qml: expected 1 match, got {p_raw.count(old)}:\n{old}")
        p_raw = p_raw.replace(old, new, 1)
    p.write_text(p_raw, encoding="utf-8")
    print("patched: shell/plugins/panels/audio/Panel.qml (#26028)")
else:
    print("shell/plugins/panels/audio/Panel.qml: already patched (#26028), skipping")
