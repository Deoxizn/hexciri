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


SHELL = "shell/shell.qml"
API = "shell/services/PluginFirstPartyServiceApi.qml"

# Upstream #23121: system update polling moves from a per-monitor bar widget
# into one session-wide service.
edit(SHELL,
     '    var allowed = ["hexciri.idle",',
     '    var allowed = ["hexciri.system-update", "hexciri.idle",',
     "first-party API allows the system-update service")

edit(SHELL,
     '      var serviceIds = ["hexciri.idle",',
     '      var serviceIds = ["hexciri.system-update", "hexciri.idle",',
     "bar exposes the system-update service")

edit(SHELL,
     """    api.peers = Qt.binding(function() {
      var target = service()
      return target && Array.isArray(target.peers) ? target.peers : []
    })
""",
     """    api.peers = Qt.binding(function() {
      var target = service()
      return target && Array.isArray(target.peers) ? target.peers : []
    })
    api.updateAvailable = Qt.binding(function() {
      var target = service()
      return target ? target.updateAvailable === true : false
    })
""",
     "bar API forwards updateAvailable")

edit(API,
     "  property bool enabled: false\n",
     "  property bool enabled: false\n  property bool updateAvailable: false\n",
     "first-party API declares updateAvailable")

print("system-update service wiring: %d edits applied" % changed)
