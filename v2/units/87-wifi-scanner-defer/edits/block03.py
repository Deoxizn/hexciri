import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


# Upstream #23265: a second NIC can report a portal while NetworkManager's
# global state stays Limited, so the sign-in UI never appeared.
edit("bin/hexciri-network-status",
     """print_verbose() {
  local route_json iface gw src prefix link

  route_json=$(ip -j route get "$internet_probe" 2>/dev/null)
  [[ -z $route_json ]] && return

  iface=$(jq -r '.[0].dev // ""' <<<"$route_json" 2>/dev/null)
  gw=$(jq -r '.[0].gateway // ""' <<<"$route_json" 2>/dev/null)
  src=$(jq -r '.[0].prefsrc // ""' <<<"$route_json" 2>/dev/null)

  [[ -z $iface ]] && return
""",
     """print_portal_iface() {
  local v4_iface=$1 v6_iface=$2 dev type state ip4 ip6 v6_portal=""
  [[ -n $v4_iface || -n $v6_iface ]] || return 0

  while IFS=: read -r dev type state ip4 ip6; do
    [[ $state == "connected" && ( $type == "wifi" || $type == "ethernet" ) ]] || continue
    if [[ $dev == "$v4_iface" && $ip4 == "portal" ]]; then
      printf 'portal_iface\\t%s\\n' "$dev"
      return 0
    fi
    if [[ $dev == "$v6_iface" && $ip6 == "portal" ]]; then
      v6_portal=$dev
    fi
  done < <(LC_ALL=C nmcli -t -f DEVICE,TYPE,STATE,IP4-CONNECTIVITY,IP6-CONNECTIVITY device status 2>/dev/null)

  if [[ -n $v6_portal ]]; then
    printf 'portal_iface\\t%s\\n' "$v6_portal"
  fi
}

print_verbose() {
  local route_json iface gw src prefix link v6_iface

  route_json=$(ip -j route get "$internet_probe" 2>/dev/null)
  iface=$(jq -r '.[0].dev // ""' <<<"$route_json" 2>/dev/null)
  v6_iface=$(ip -6 -j route get 2606:4700:4700::1111 2>/dev/null | jq -r '.[0].dev // ""' 2>/dev/null)
  print_portal_iface "$iface" "$v6_iface"
  [[ -n $iface ]] || return 0

  gw=$(jq -r '.[0].gateway // ""' <<<"$route_json" 2>/dev/null)
  src=$(jq -r '.[0].prefsrc // ""' <<<"$route_json" 2>/dev/null)
""",
     "network-status: report a portal on the default-route link")

edit("shell/plugins/panels/network/Model.js",
     """function connectivityState(kind, connectivity, states, checksEnabled, limitedSettled) {
  if (kind === "disconnected") return "none"
  // Ignore stale cached results when the operator has disabled probing.
  if (!checksEnabled) return "unknown"
  if (connectivity === states.Portal) return "portal"
""",
     """function connectivityState(kind, connectivity, states, checksEnabled, limitedSettled, portalIface) {
  if (kind === "disconnected") return "none"
  // Ignore stale cached results when the operator has disabled probing.
  if (!checksEnabled) return "unknown"
  if (connectivity === states.Portal) return "portal"
  // NetworkManager ranks Limited (3) above Portal (2), so on a multi-NIC host
  // with another Limited link global connectivity stays Limited even while one
  // link reports portal. Promote non-Full states when a link reports portal.
  if (connectivity !== states.Full && portalIface) return "portal"
""",
     "Model: a per-link portal promotes Limited")

edit("shell/plugins/panels/network/Panel.qml",
     """  }, connectivityChecksEnabled, limitedSettled)
""",
     """  }, connectivityChecksEnabled, limitedSettled, portalIface)
""",
     "panel: pass the per-link portal to the model")

edit("shell/plugins/panels/network/Panel.qml",
     """  readonly property bool nativeLimited: Networking.connectivity === NetworkConnectivity.Limited
  property bool limitedSettled: false
  onNativeLimitedChanged: if (!nativeLimited) limitedSettled = false
""",
     """  readonly property bool nativeLimited: Networking.connectivity === NetworkConnectivity.Limited
  readonly property bool nativeFull: Networking.connectivity === NetworkConnectivity.Full
  property bool limitedSettled: false
  // The default-route link NetworkManager reports as portal, if any.
  property string portalIface: ""
  property int detailsGeneration: 0
  property int detailsRequest: -1
  readonly property string connectedLinksKey: {
    var devices = networkDevices || []
    var names = []
    for (var i = 0; i < devices.length; i++) {
      var device = devices[i]
      if (device && device.connected && device.name) names.push(device.name)
    }
    return names.sort().join(",")
  }
  onNativeLimitedChanged: if (!nativeLimited) limitedSettled = false
  onNativeFullChanged: if (nativeFull) resetPortalIface()
  onConnectedLinksKeyChanged: resetPortalIface()

  function resetPortalIface() {
    detailsGeneration++
    var gen = detailsGeneration
    Qt.callLater(function() {
      if (detailsGeneration === gen && portalIface !== "") portalIface = ""
    })
  }

  function startDetailsRead() {
    if (detailsProc.running) return
    detailsRequest = detailsGeneration
    detailsProc.running = true
  }
""",
     "panel: portal state, generation and connected-links key")

edit("shell/plugins/panels/network/Panel.qml",
     """  onConnectionKeyChanged: Qt.callLater(checkConnectivity)
  onConnectivityChecksEnabledChanged: Qt.callLater(checkConnectivity)
""",
     """  onConnectionKeyChanged: {
    resetPortalIface()
    Qt.callLater(checkConnectivity)
  }
  onConnectivityChecksEnabledChanged: {
    if (!connectivityChecksEnabled) resetPortalIface()
    Qt.callLater(checkConnectivity)
  }
""",
     "panel: reset the portal state when the link changes")

edit("shell/plugins/panels/network/Panel.qml",
     """    if (!detailsProc.running) detailsProc.running = true
    if (!dnsProc.running) {
""",
     """    startDetailsRead()
    if (!dnsProc.running) {
""",
     "panel: refresh starts a tracked details read")

edit("shell/plugins/panels/network/Panel.qml",
     """  function updateDetails(raw) {
    var next = Model.parseKeyValue(raw)
""",
     """  function updateDetails(raw) {
    var next = Model.parseKeyValue(raw)
    if (detailsRequest === detailsGeneration) {
      portalIface = connectivityChecksEnabled && kind !== "disconnected" && !nativeFull
        ? (next.portal_iface || "")
        : ""
    }
""",
     "panel: read portal_iface from a current details sample")

edit("shell/plugins/panels/network/Panel.qml",
     """    onTriggered: if (!detailsProc.running) detailsProc.running = true
""",
     """    onTriggered: root.startDetailsRead()
""",
     "panel: poll through the tracked details read")

print("multi-NIC portal: %d edits applied" % changed)
