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


MODEL = "shell/plugins/panels/network/Model.js"
PANEL = "shell/plugins/panels/network/Panel.qml"

# Upstream #23641: iwd can report the in-use AP with signal 0 while connected;
# read the live station dBm from `iw dev <iface> link` without scanning.
edit(MODEL,
     """function parseActiveApSignal(raw) {
  var lines = String(raw || "").split(/\\r?\\n/)
  for (var i = 0; i < lines.length; i++) {
    var match = /^\\*:(\\d+)$/.exec(lines[i].trim())
    if (match) return parseInt(match[1], 10)
  }
  return -1
}
""",
     """function parseActiveApSignal(raw) {
  var lines = String(raw || "").split(/\\r?\\n/)
  for (var i = 0; i < lines.length; i++) {
    var match = /^\\*:(\\d+)$/.exec(lines[i].trim())
    if (match) return parseInt(match[1], 10)
  }
  return -1
}

// iwd-backed NetworkManager can report the in-use access point with signal 0
// until a scan refreshes it, even while the station is connected. `iw dev
// <iface> link` reads the live station dBm without scanning; map it through
// NetworkManager's connected-station formula.
function parseIwLinkSignal(raw) {
  var match = /^\\s*signal:\\s*(-?\\d+(?:\\.\\d+)?)\\s*dBm\\s*$/m.exec(String(raw || ""))
  if (!match) return -1
  var dbm = Math.min(Math.max(parseFloat(match[1]), -90), -20)
  return Math.round(dbm + 120)
}
""",
     "Model parses the live iw signal")

edit(MODEL,
     "    parseActiveApSignal: parseActiveApSignal,\n",
     "    parseActiveApSignal: parseActiveApSignal,\n    parseIwLinkSignal: parseIwLinkSignal,\n",
     "Model exports it")

edit(PANEL,
     """  // Filled by activeApSignalPoll from nmcli while the connected network has no
  // strength of its own to report.
""",
     """  // Filled by activeApSignalPoll from nmcli (or the live iw link reading when
  // iwd reports the in-use access point as 0) while the connected network has
  // no strength of its own to report.
""",
     "Panel comment")

edit(PANEL,
     "  property int activeApSignalRequest: -1\n",
     "  property int activeApSignalRequest: -1\n  property int linkSignalRequest: -1\n",
     "Panel link request")

edit(PANEL,
     "    if (activeApSignalProc.running) return\n",
     "    if (activeApSignalProc.running || linkSignalProc.running) return\n",
     "Panel poll guard")

edit(PANEL,
     """    activeApSignal = Model.parseActiveApSignal(raw)
  }
""",
     """    var strength = Model.parseActiveApSignal(raw)
    if (strength > 0 || !needsActiveApSignal || !wifiDevice || !wifiDevice.name) {
      activeApSignal = strength
      return
    }
    linkSignalRequest = activeApSignalRequest
    linkSignalProc.running = true
  }

  function finishLinkSignal(raw) {
    if (linkSignalRequest !== activeApSignalGeneration) {
      if (needsActiveApSignal) activeApSignalPoll.restart()
      return
    }
    activeApSignal = Model.parseIwLinkSignal(raw)
  }
""",
     "Panel falls back to iw link")

edit(PANEL,
     """  Timer {
    id: activeApSignalPoll
""",
     """  // iwd can leave the in-use access point at 0 in the cached list above; the
  // live station signal is available without scanning.
  Process {
    id: linkSignalProc
    command: ["iw", "dev", root.wifiDevice ? root.wifiDevice.name : "", "link"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.finishLinkSignal(text)
    }
  }

  Timer {
    id: activeApSignalPoll
""",
     "Panel runs iw link")

print("live Wi-Fi signal fallback: %d edits applied" % changed)
