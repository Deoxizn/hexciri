import os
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

# --- Upstream #22808 (2026-12-11): abort in-flight Wi-Fi scans before a
# network speed test. Opening the network panel can start a multi-band
# hardware scan that runs 15+ seconds on Wi-Fi 7 radios; turning scannerEnabled
# off only stops future sweeps. iw is opportunistic, so the helper guards on it.
speedtest = fork + "/bin/hexciri-network-speedtest"
with open(speedtest) as f:
    st = f.read()

ABORT_FN = r'''abort_wifi_scans() {
  local net_path iw_bin wireless iface

  if (( EUID == 0 )); then
    net_path=/sys/class/net
    iw_bin=/usr/bin/iw
  else
    net_path=${HEXCIRI_NET_PATH:-/sys/class/net}
    iw_bin=${HEXCIRI_IW_BINARY:-/usr/bin/iw}
  fi

  [[ -x $iw_bin ]] || return 0
  shopt -s nullglob
  for wireless in "$net_path"/*/wireless; do
    iface=${wireless%/wireless}
    iface=${iface##*/}
    [[ -r $net_path/$iface/operstate && $(<"$net_path/$iface/operstate") == up ]] || continue
    [[ $iface =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}$ ]] || continue
    if (( EUID == 0 )); then
      "$iw_bin" dev "$iface" scan abort >/dev/null 2>&1 || true
    elif command -v sudo >/dev/null 2>&1; then
      sudo -n "$iw_bin" dev "$iface" scan abort >/dev/null 2>&1 || true
    fi
  done
  shopt -u nullglob
}

'''

_st_old = 'client=${HEXCIRI_SPEEDTEST_BINARY:-/usr/lib/hexciri/speedtest}\n\nif (( $# != 1 ))'
_st_new = 'client=${HEXCIRI_SPEEDTEST_BINARY:-/usr/lib/hexciri/speedtest}\n\n' + ABORT_FN + 'if (( $# != 1 ))'
if 'abort_wifi_scans() {' in st:
    print("network speedtest scan abort: already present, skipping")
elif st.count(_st_old) == 1:
    st = st.replace(_st_old, _st_new, 1)
    _call_old = 'else\n  # The client replaces this script, so the panel stopping it stops the'
    _call_new = 'else\n  abort_wifi_scans\n  # The client replaces this script, so the panel stopping it stops the'
    if st.count(_call_old) != 1:
        _die("network speedtest exec anchor occurs %d times, want 1" % st.count(_call_old))
    st = st.replace(_call_old, _call_new, 1)
    with open(speedtest, "w") as f:
        f.write(st)
    print("patched: network speedtest aborts in-flight Wi-Fi scans first")
else:
    _die("network speedtest anchor occurs %d times, want exactly 1" % st.count(_st_old))
if st.count("abort_wifi_scans") < 2:
    _die("network speedtest abort helper missing after edit")

# Summoning the speed test releases the periodic scanner now, not on the close
# fade, so Quickshell cannot arm a fresh scan after the launcher aborted one.
_sum_old = "  function summonSpeedTest() {\n    controller.hide()\n    cancelPasswordPrompt()\n"
_sum_new = "  function summonSpeedTest() {\n    controller.hide()\n    cancelPasswordPrompt()\n    releaseScanner()\n"
with open(panel) as f:
    raw = f.read()
if _sum_new in raw:
    print("network Panel summonSpeedTest releaseScanner: already present, skipping")
elif raw.count(_sum_old) == 1:
    with open(panel, "w") as f:
        f.write(raw.replace(_sum_old, _sum_new, 1))
    print("patched: network Panel releases the scanner before the speed test")
else:
    _die("network Panel summonSpeedTest anchor occurs %d times, want exactly 1" % raw.count(_sum_old))

# Narrow sudoers rule: only `iw dev <iface> scan abort`, valid interface names.
sudoers = fork + "/etc/sudoers.d/hexciri-network-speedtest"
os.makedirs(os.path.dirname(sudoers), exist_ok=True)
with open(sudoers, "w") as f:
    f.write("""# Opening the network panel starts a multi-band hardware scan that can run
# longer than a speed test and take the radio off-channel while measuring.
# Aborting an in-flight scan requires CAP_NET_ADMIN, so grant only `iw dev
# <iface> scan abort` for valid interface names.
%wheel ALL=(root) NOPASSWD: /usr/bin/iw ^dev [A-Za-z0-9_][A-Za-z0-9_.-]* scan abort$
""")
os.chmod(sudoers, 0o440)
print("placed: etc/sudoers.d/hexciri-network-speedtest (narrow iw scan abort rule)")
