import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Bar-widget facade fix (found live by OpenCode on Devi's PC 2026-12-09):
# the printer widget resolves its service through
# bar.shell.firstPartyServiceFor("hexciri.printer"), but the scoped shell
# Nyxiri's bar hands widgets only exposes a narrow proxy for the five
# services in the allowlists below (idle, media, nightlight,
# notifications, remote-session). hexciri.printer is not in either list,
# so the lookup returns null, `present` is false, the widget hides, the
# service never attaches, and status.py never runs. The power panel has
# the same bug for hexciri.battery. Upstream has the same gap, but its
# stock bar is first-party, so its widgets get the full shell (no
# allowlist) and never hit the scoped-shell path; Hexciri with Nyxiri
# does. The proxy (PluginFirstPartyServiceApi.qml) intentionally has no
# generic property or method forwarding, so adding the ids to the lists
# alone is not enough: the properties and methods the panels read must
# be added to the proxy and forwarded in pluginFirstPartyServiceFor.
#
# Folded into unit 197 instead of a new unit, per Devi 2026-12-09: no
# more new units for fixes, he does not want to consolidate units every
# week. MANIFEST is unchanged (still 150). Unit 197 is anchor_edit, so
# the hash change forces a full fresh replay on update, which re-applies
# 197 (and 198 after it) in MANIFEST order.
REPLACEMENTS = [
    # pluginFirstPartyServiceFor gate: printer + battery may be looked up.
    ("shell/shell.qml",
     '    var allowed = ["hexciri.system-update", "hexciri.idle", "hexciri.media", "hexciri.nightlight", "hexciri.notifications", "hexciri.remote-session"]\n',
     '    var allowed = ["hexciri.system-update", "hexciri.idle", "hexciri.media", "hexciri.nightlight", "hexciri.notifications", "hexciri.remote-session", "hexciri.printer", "hexciri.battery"]\n',
     "facade allowed: printer + battery",
     None),
    # createScopedPluginShell: pre-construct the narrow proxies for the
    # two new services when the bar has bar capabilities.
    ("shell/shell.qml",
     '      var serviceIds = ["hexciri.system-update", "hexciri.idle", "hexciri.media", "hexciri.nightlight", "hexciri.notifications", "hexciri.remote-session"]\n',
     '      var serviceIds = ["hexciri.system-update", "hexciri.idle", "hexciri.media", "hexciri.nightlight", "hexciri.notifications", "hexciri.remote-session", "hexciri.printer", "hexciri.battery"]\n',
     "facade serviceIds: printer + battery",
     None),
    # pluginFirstPartyServiceFor: forward the printer/battery methods to
    # the real service, same guarded pattern as the existing _xxx vars.
    # printTestPage/searchSupply return the target's value (default
    # false); the rest are fire-and-forget.
    ("shell/shell.qml",
     '      _refresh: function() {\n'
     '        var target = service()\n'
     '        if (target && typeof target.refresh === "function") target.refresh()\n'
     '      }\n'
     '    })\n',
     '      _refresh: function() {\n'
     '        var target = service()\n'
     '        if (target && typeof target.refresh === "function") target.refresh()\n'
     '      },\n'
     '      _attach: function(widget) {\n'
     '        var target = service()\n'
     '        if (target && typeof target.attach === "function") target.attach(widget)\n'
     '      },\n'
     '      _detach: function(widget) {\n'
     '        var target = service()\n'
     '        if (target && typeof target.detach === "function") target.detach(widget)\n'
     '      },\n'
     '      _cancelJobs: function(ids) {\n'
     '        var target = service()\n'
     '        if (target && typeof target.cancelJobs === "function") target.cancelJobs(ids)\n'
     '      },\n'
     '      _makeDefault: function(printer) {\n'
     '        var target = service()\n'
     '        if (target && typeof target.makeDefault === "function") target.makeDefault(printer)\n'
     '      },\n'
     '      _openSettings: function() {\n'
     '        var target = service()\n'
     '        if (target && typeof target.openSettings === "function") target.openSettings()\n'
     '      },\n'
     '      _printTestPage: function(printer) {\n'
     '        var target = service()\n'
     '        return target && typeof target.printTestPage === "function" ? target.printTestPage(printer) : false\n'
     '      },\n'
     '      _refreshPrinter: function() {\n'
     '        var target = service()\n'
     '        if (target && typeof target.refresh === "function") target.refresh()\n'
     '      },\n'
     '      _resume: function(printer) {\n'
     '        var target = service()\n'
     '        if (target && typeof target.resume === "function") target.resume(printer)\n'
     '      },\n'
     '      _searchSupply: function(printer, marker) {\n'
     '        var target = service()\n'
     '        return target && typeof target.searchSupply === "function" ? target.searchSupply(printer, marker) : false\n'
     '      },\n'
     '      _refreshPowerProfile: function() {\n'
     '        var target = service()\n'
     '        if (target && typeof target.refreshPowerProfile === "function") target.refreshPowerProfile()\n'
     '      }\n'
     '    })\n',
     "facade forwarders: printer + battery methods",
     None),
    # pluginFirstPartyServiceFor: forward the four properties the panels
    # read (printer present/status, battery usage/activePowerProfile).
    ("shell/shell.qml",
     '    api.peers = Qt.binding(function() {\n'
     '      var target = service()\n'
     '      return target && Array.isArray(target.peers) ? target.peers : []\n'
     '    })\n',
     '    api.peers = Qt.binding(function() {\n'
     '      var target = service()\n'
     '      return target && Array.isArray(target.peers) ? target.peers : []\n'
     '    })\n'
     '    api.present = Qt.binding(function() {\n'
     '      var target = service()\n'
     '      return target ? target.present === true : false\n'
     '    })\n'
     '    api.status = Qt.binding(function() {\n'
     '      var target = service()\n'
     '      return target ? target.status : null\n'
     '    })\n'
     '    api.usage = Qt.binding(function() {\n'
     '      var target = service()\n'
     '      return target ? target.usage : null\n'
     '    })\n'
     '    api.activePowerProfile = Qt.binding(function() {\n'
     '      var target = service()\n'
     '      return target ? String(target.activePowerProfile || "") : ""\n'
     '    })\n',
     "facade bindings: present/status/usage/activePowerProfile",
     None),
    # Proxy properties: what the printer and power panels read.
    ("shell/services/PluginFirstPartyServiceApi.qml",
     '  property bool stayAwake: false\n'
     '  property bool enabled: false\n'
     '  property bool updateAvailable: false\n'
     '  property bool doNotDisturb: false\n'
     '  property var activePlayer: null\n'
     '  property var sourcePlayers: []\n'
     '  property bool active: false\n'
     '  property var peers: []\n',
     '  property bool stayAwake: false\n'
     '  property bool enabled: false\n'
     '  property bool updateAvailable: false\n'
     '  property bool doNotDisturb: false\n'
     '  property var activePlayer: null\n'
     '  property var sourcePlayers: []\n'
     '  property bool active: false\n'
     '  property var peers: []\n'
     '  property bool present: false\n'
     '  property var status: null\n'
     '  property var usage: null\n'
     '  property string activePowerProfile: ""\n',
     "proxy properties: present/status/usage/activePowerProfile",
     None),
    # Proxy _xxx vars for the printer/battery methods.
    ("shell/services/PluginFirstPartyServiceApi.qml",
     '  property var _setIdleEnabled: null\n'
     '  property var _setNightlight: null\n'
     '  property var _setDoNotDisturb: null\n'
     '  property var _runAction: null\n'
     '  property var _playerKey: null\n'
     '  property var _selectPlayer: null\n'
     '  property var _refresh: null\n',
     '  property var _setIdleEnabled: null\n'
     '  property var _setNightlight: null\n'
     '  property var _setDoNotDisturb: null\n'
     '  property var _runAction: null\n'
     '  property var _playerKey: null\n'
     '  property var _selectPlayer: null\n'
     '  property var _refresh: null\n'
     '  property var _attach: null\n'
     '  property var _detach: null\n'
     '  property var _cancelJobs: null\n'
     '  property var _makeDefault: null\n'
     '  property var _openSettings: null\n'
     '  property var _printTestPage: null\n'
     '  property var _refreshPrinter: null\n'
     '  property var _resume: null\n'
     '  property var _searchSupply: null\n'
     '  property var _refreshPowerProfile: null\n',
     "proxy vars: printer + battery methods",
     None),
    # Proxy methods, gated on serviceId like the existing ones. refresh()
    # keeps its remote-session dispatch and also dispatches to the
    # printer's refresh when the proxy fronts hexciri.printer.
    ("shell/services/PluginFirstPartyServiceApi.qml",
     '  function refresh() {\n'
     '    if (serviceId === "hexciri.remote-session" && _refresh) _refresh()\n'
     '  }\n'
     '}\n',
     '  function refresh() {\n'
     '    if (serviceId === "hexciri.remote-session" && _refresh) _refresh()\n'
     '    else if (serviceId === "hexciri.printer" && _refreshPrinter) _refreshPrinter()\n'
     '  }\n'
     '\n'
     '  function attach(widget) {\n'
     '    if (serviceId === "hexciri.printer" && _attach) _attach(widget)\n'
     '  }\n'
     '\n'
     '  function detach(widget) {\n'
     '    if (serviceId === "hexciri.printer" && _detach) _detach(widget)\n'
     '  }\n'
     '\n'
     '  function cancelJobs(ids) {\n'
     '    if (serviceId === "hexciri.printer" && _cancelJobs) _cancelJobs(ids)\n'
     '  }\n'
     '\n'
     '  function makeDefault(printer) {\n'
     '    if (serviceId === "hexciri.printer" && _makeDefault) _makeDefault(printer)\n'
     '  }\n'
     '\n'
     '  function openSettings() {\n'
     '    if (serviceId === "hexciri.printer" && _openSettings) _openSettings()\n'
     '  }\n'
     '\n'
     '  function printTestPage(printer) {\n'
     '    return serviceId === "hexciri.printer" && _printTestPage ? _printTestPage(printer) : false\n'
     '  }\n'
     '\n'
     '  function resume(printer) {\n'
     '    if (serviceId === "hexciri.printer" && _resume) _resume(printer)\n'
     '  }\n'
     '\n'
     '  function searchSupply(printer, marker) {\n'
     '    return serviceId === "hexciri.printer" && _searchSupply ? _searchSupply(printer, marker) : false\n'
     '  }\n'
     '\n'
     '  function refreshPowerProfile() {\n'
     '    if (serviceId === "hexciri.battery" && _refreshPowerProfile) _refreshPowerProfile()\n'
     '  }\n'
     '}\n',
     "proxy methods: printer + battery",
     None),
]


def _die(msg):
    sys.exit("printer-facade-edits: " + msg)


for path, old, new, label, marker in REPLACEMENTS:
    full = root + "/" + path
    try:
        with open(full, encoding="utf-8") as f:
            text = f.read()
    except FileNotFoundError:
        _die("%s: file not found: %s" % (label, full))
    done = marker if marker is not None else new
    if done in text:
        print("%s: already present, skipping" % label)
        continue
    if text.count(old) != 1:
        _die("%s: anchor not found exactly once in %s (count %d)" % (label, path, text.count(old)))
    text = text.replace(old, new, 1)
    with open(full, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s" % label)
    changed.append(label)

print("block02: %d patched, %d total" % (len(changed), len(REPLACEMENTS)))
