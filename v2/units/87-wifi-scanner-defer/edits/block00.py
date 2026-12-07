import sys

fork = sys.argv[1]
panel = fork + "/shell/plugins/panels/network/Panel.qml"

SET_OLD = ("    if (scannerDevice)\n"
           "      scannerDevice.scannerEnabled = enabled\n"
           "  }\n")
SET_NEW = ("    if (scannerDevice && scannerDevice.scannerEnabled !== enabled)\n"
           "      scannerDevice.scannerEnabled = enabled\n"
           "  }\n"
           "\n"
           "  function otherPanelOpen() {\n"
           "    if (!bar || typeof bar.moduleWidgets !== \"function\") return false\n"
           "    var peers = bar.moduleWidgets(moduleName)\n"
           "    for (var i = 0; i < peers.length; i++)\n"
           "      if (peers[i] && peers[i] !== root && peers[i].opened === true) return true\n"
           "    return false\n"
           "  }\n"
           "\n"
           "  function releaseScanner() {\n"
           "    if (!scannerDevice) return\n"
           "    if (otherPanelOpen()) scannerDevice = null\n"
           "    else setScannerEnabled(false)\n"
           "  }\n")

DESTROY_OLD = ("  Component.onDestruction: {\n"
               "    if (scannerDevice) scannerDevice.scannerEnabled = false\n"
               "  }\n")
DESTROY_NEW = ("  Component.onDestruction: {\n"
               "    if (scannerDevice && !otherPanelOpen()) scannerDevice.scannerEnabled = false\n"
               "  }\n")

OPEN_OLD = "      refresh(true)\n"
OPEN_NEW = "      refresh(!(wifiDevice && wifiDevice.scannerEnabled))\n"

CLOSE_OLD = ("      internetPingPacketLoss = 0\n"
             "      setScannerEnabled(false)\n"
             "    }\n"
             "  }\n")
CLOSE_NEW = ("      internetPingPacketLoss = 0\n"
             "      // Quickshell's WifiDevice.scannerEnabled write is synchronous on D-Bus\n"
             "      // (~80-100ms), so wait for KeyboardPanel's close fade to finish\n"
             "      // (panel.onVisibleChanged) before releasing it; release now only if the\n"
             "      // panel is already hidden.\n"
             "      if (!panel.visible) releaseScanner()\n"
             "    }\n"
             "  }\n")

LOADER_OLD = ("    open: root.opened\n"
              "    focusTarget: panel.loadedContent\n")
LOADER_NEW = ("    open: root.opened\n"
              "    onVisibleChanged: if (!visible && !root.opened) root.releaseScanner()\n"
              "    focusTarget: panel.loadedContent\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(panel) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: shell/plugins/panels/network/Panel.qml not in fork output, scanner defer skipped")
    sys.exit(0)

if "function releaseScanner()" in raw:
    print("network Panel.qml scanner defer already present, skipping")
else:
    for name, anchor in (("setScannerEnabled body", SET_OLD),
                         ("Component.onDestruction", DESTROY_OLD),
                         ("onOpenedChanged open refresh", OPEN_OLD),
                         ("onOpenedChanged close branch", CLOSE_OLD),
                         ("KeyboardPanel open", LOADER_OLD)):
        if raw.count(anchor) != 1:
            _die('network Panel.qml anchor %s occurs %d times, want exactly 1' % (name, raw.count(anchor)))
    if 'moduleName: "hexciri.network"' not in raw:
        _die('network Panel.qml moduleName is not "hexciri.network", refusing to patch against an unexpected rename state')
    raw = raw.replace(SET_OLD, SET_NEW, 1)
    raw = raw.replace(DESTROY_OLD, DESTROY_NEW, 1)
    raw = raw.replace(OPEN_OLD, OPEN_NEW, 1)
    raw = raw.replace(CLOSE_OLD, CLOSE_NEW, 1)
    raw = raw.replace(LOADER_OLD, LOADER_NEW, 1)
    with open(panel, "w") as f:
        f.write(raw)
    print("patched: network Panel.qml scanner defer added")

with open(panel) as f:
    raw = f.read()
for needle in ("scannerDevice.scannerEnabled !== enabled",
               "function otherPanelOpen()",
               "function releaseScanner()",
               "if (scannerDevice && !otherPanelOpen()) scannerDevice.scannerEnabled = false",
               "refresh(!(wifiDevice && wifiDevice.scannerEnabled))",
               "if (!panel.visible) releaseScanner()",
               "onVisibleChanged: if (!visible && !root.opened) root.releaseScanner()"):
    if raw.count(needle) != 1:
        _die('patched network Panel.qml lacks %r exactly once (%d)' % (needle, raw.count(needle)))
if 'moduleName: "hexciri.network"' not in raw:
    _die('patched network Panel.qml lost moduleName "hexciri.network"')
print("network Panel.qml edit verified (redundant-write skip + peer-aware release + deferred disable)")
