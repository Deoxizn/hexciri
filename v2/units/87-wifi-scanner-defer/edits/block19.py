import sys

root = sys.argv[1]
fp = root + "/shell/plugins/panels/network/Panel.qml"

with open(fp, encoding="utf-8") as f:
    s = f.read()

changed = 0


def replace(old, new, label, marker=None):
    global s, changed
    if (marker and marker in s) or (old not in s and new in s):
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        sys.exit("ERROR: anchor occurs %d times, want 1: %s" % (s.count(old), label))
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)


# --- #24571: radio/signal state, order settling, row update batching ---
replace(
    """  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property var wifiNetworkObjects: wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
""",
    """  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property bool wifiRadioOn: !!wifiDevice && Networking.wifiEnabled
  readonly property var wifiNetworkObjects: wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
""",
    "Panel wifiRadioOn property",
)

replace(
    """  readonly property string wifiStateKey: Model.wifiStateKey(wifiNetworkObjects)
  readonly property var connectedWifiNetwork: findConnectedWifiNetwork()
  property var wifiNetworks: []
  property bool scanning: false
  property bool wifiStationAvailable: false
""",
    """  readonly property string wifiStateKey: Model.wifiStateKey(wifiNetworkObjects)
  // Only an open panel shows the rows' signal.
  readonly property string wifiSignalKey: opened ? Model.wifiSignalKey(wifiNetworkObjects, wifiOrderHeld) : ""
  readonly property var connectedWifiNetwork: findConnectedWifiNetwork()
  property var wifiNetworks: []
  property bool scanning: false
  // Off while the scan started by opening the panel lands, so the list opens
  // sorted by signal, then on until it closes, so later scans don't move rows.
  property bool wifiOrderSettled: false
  readonly property bool wifiOrderHeld: wifiOrderSettled || passwordSsid !== ""
  property bool wifiRowsUpdating: false
  property bool wifiStationAvailable: false
""",
    "Panel wifiSignalKey and row ordering state",
)

# --- #25365 + #22937: structured failure state and validation stderr ---
replace(
    """  property string failureSsid: ""
  property string failureReason: ""
  property string failureKind: ""  // the actionKind that failed
  property string passwordSsid: ""
""",
    """  property string failureSsid: ""
  property string failureKind: ""  // the actionKind that failed
  property int failureCode: -1
  property bool failureNeedsCredentials: false
  property bool failureTimedOut: false
  property string failureValidationStderr: ""
  readonly property string failureReason: {
    if (failureSsid === "") return ""
    if (failureTimedOut) {
      if (failureKind === "connect") return Commons.I18n.t("network.timedOutConnecting")
      if (failureKind === "disconnect") return Commons.I18n.t("network.timedOutDisconnecting")
      return Commons.I18n.t("network.timedOutForgetting")
    }
    if (failureValidationStderr !== "") return Model.wifiCredentialValidationError(failureValidationStderr, Commons.I18n.t)
    return networkFailureReason(failureCode, failureNeedsCredentials)
  }
  property string passwordSsid: ""
""",
    "Panel structured failure state",
)

replace(
    """      scanRestart.stop()
      // Reset throughput tracking so the next open doesn't compute a fake
""",
    """      scanRestart.stop()
      wifiOrderSettled = false
      // Reset throughput tracking so the next open doesn't compute a fake
""",
    "Panel resets wifi order on close",
)

replace(
    """  onPasswordSsidChanged: {
    if (passwordSsid === "" && opened) {
      passwordText = ""
      Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
    }
  }
""",
    """  onPasswordSsidChanged: {
    if (passwordSsid === "" && opened) {
      passwordText = ""
      Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
    }
    // Reconciles rows whose removal or reordering was deferred while typing.
    if (passwordSsid === "") Qt.callLater(rebuildWifiRows)
  }
""",
    "Panel rebuilds rows after prompt closes",
)

replace(
    """  onWifiDeviceChanged: {
    setScannerEnabled(true)
    syncWifiNetworks()
    resetActiveApSignal()
  }

  onWifiNetworkObjectsChanged: syncWifiNetworks()
  onWifiStateKeyChanged: Qt.callLater(rebuildWifiRows)
""",
    """  // A retained prompt can outlive the last scan and block keyboard navigation.
  onWifiRadioOnChanged: if (!wifiRadioOn && passwordSsid !== "") cancelPasswordPrompt()

  onWifiDeviceChanged: {
    setScannerEnabled(true)
    syncWifiNetworks()
    resetActiveApSignal()
  }

  // A scan reports its networks one at a time, dozens in a burst, so gather
  // them into one update of the list. An action can't wait for that: a network
  // may drop and start reconnecting in between.
  onWifiNetworkObjectsChanged: wifiRowsUpdate.start()
  onWifiSignalKeyChanged: if (opened) wifiRowsUpdate.start()
  onWifiStateKeyChanged: {
    Qt.callLater(checkWifiActions)
    wifiRowsUpdate.start()
  }

  function hoverWifiRow(index, actionFocused) {
    // Moving the cursor also scrolls the list. Keep it on the prompt while typing.
    if (passwordSsid !== "") return
    cursorActive = true
    focusSection = "wifi"
    selectedIndex = index
    wifiActionFocused = actionFocused
  }
""",
    "Panel WiFi handlers, row hover, row update timer dispatch",
)

replace(
    """  function rebuildWifiRows() {
    var nets = []
""",
    """  function checkWifiActions() {
    var networks = wifiNetworkObjects || []
    for (var i = 0; i < networks.length; i++) checkActionCompletion(networks[i])
  }

  function rebuildWifiRows() {
    var nets = []
""",
    "Panel checkWifiActions",
    marker="function checkWifiActions()",
)

replace(
    """    nets = Model.sortWifiRows(nets, passwordSsid !== "" ? wifiNetworks : null)
    // A new model rebuilds every delegate, which takes focus from a passphrase
    // being typed, so identical rows are left in place.
    if (JSON.stringify(nets) === JSON.stringify(wifiNetworks)) return
    var selected = wifiNetworks[selectedIndex]
    cursorSsid = selected ? selected.ssid : null
    wifiNetworks = nets
""",
    """    // Pin rows up to the open prompt so scans never shift the editor vertically.
    nets = Model.sortWifiRows(nets, wifiOrderHeld ? wifiNetworks : null, wifiRadioOn ? passwordSsid : "")
    if (JSON.stringify(nets) === JSON.stringify(wifiNetworks)) return
    var selected = wifiNetworks[selectedIndex]
    cursorSsid = selected ? selected.ssid : null
    wifiRowsUpdating = true
    wifiNetworks = nets
    wifiRowsUpdating = false
""",
    "Panel pinned sort and update guard",
)

replace(
    """  function requiresCredentials(security) {
    return Model.requiresCredentials(security, WifiSecurityType.Open, WifiSecurityType.Owe)
  }
""",
    """  function requiresCredentials(security) {
    return Model.requiresCredentials(security, WifiSecurityType.Open, WifiSecurityType.Owe)
  }

  function isEnterpriseSecurity(security) {
    return security === WifiSecurityType.Wpa2Eap || security === WifiSecurityType.WpaEap
      || security === WifiSecurityType.Wpa3SuiteB192
  }
""",
    "Panel enterprise security helper",
    marker="function isEnterpriseSecurity(security)",
)

replace(
    """    actionKind = kind
    failureSsid = ""
    failureReason = ""
""",
    """    actionKind = kind
    failureSsid = ""
    failureTimedOut = false
    failureValidationStderr = ""
""",
    "Panel runNetworkAction clears failure fields",
)

replace(
    """    if (actionKind === "connect" && passwordSsid === actionSsid) passwordSsid = ""
    failureSsid = ""
    failureReason = ""
    actionSsid = ""
""",
    """    if (actionKind === "connect" && passwordSsid === actionSsid) passwordSsid = ""
    failureSsid = ""
    failureTimedOut = false
    failureValidationStderr = ""
    actionSsid = ""
""",
    "Panel clearNetworkAction clears failure fields",
)

replace(
    """  function failNetworkAction(network, reason) {
    if (!network || actionKind === "" || actionSsid !== (network.name || "")) return
    actionTimeout.stop()
    failureSsid = actionSsid
    failureKind = actionKind
    failureReason = networkFailureReason(reason, requiresCredentials(network.security))
    actionSsid = ""
    actionKind = ""
    refresh()
  }
""",
    """  function failNetworkAction(network, reason, validationStderr) {
    if (!network || actionKind === "" || actionSsid !== (network.name || "")) return
    actionTimeout.stop()
    failureSsid = actionSsid
    failureKind = actionKind
    failureCode = reason
    failureNeedsCredentials = requiresCredentials(network.security)
    failureTimedOut = false
    failureValidationStderr = validationStderr || ""
    actionSsid = ""
    actionKind = ""
    refresh()
  }
""",
    "Panel failNetworkAction stores structured failure",
)

replace(
    """  function shouldRepromptPassphrase(reason, needsCredentials) {
    return Model.shouldRepromptPassphrase(reason, needsCredentials, connectionFailReasons)
  }
""",
    """  function shouldRepromptPassphrase(reason, needsCredentials, isEnterprise) {
    return Model.shouldRepromptPassphrase(reason, needsCredentials, connectionFailReasons, isEnterprise)
  }
""",
    "Panel passes enterprise flag to reprompt check",
)

replace(
    """    if (settled && failureKind === "connect" && failureReason !== "" && failureSsid === (network.name || "")) {
      failureSsid = ""
      failureReason = ""
    }
""",
    """    if (settled && failureKind === "connect" && failureReason !== "" && failureSsid === (network.name || "")) {
      failureSsid = ""
      failureTimedOut = false
      failureValidationStderr = ""
    }
""",
    "Panel clears failure fields once connected",
)

replace(
    """  Process {
    id: dnsProc
""",
    """  Timer {
    id: wifiRowsUpdate
    interval: 60
    onTriggered: root.syncWifiNetworks()
  }

  Timer {
    id: wifiOrderSettle
    interval: 4000
    running: root.opened
    onTriggered: root.wifiOrderSettled = true
  }

  Process {
    id: dnsProc
""",
    "Panel row update and order settle timers",
    marker="id: wifiRowsUpdate",
)

replace(
    """    onTriggered: {
      if (!root.actionKind) return
      var reason
      if (root.actionKind === "connect") reason = Commons.I18n.t("network.timedOutConnecting")
      else if (root.actionKind === "disconnect") reason = Commons.I18n.t("network.timedOutDisconnecting")
      else reason = Commons.I18n.t("network.timedOutForgetting")
      root.failureSsid = root.actionSsid
      root.failureKind = root.actionKind
      root.failureReason = reason
      root.actionSsid = ""
      root.actionKind = ""
      root.refresh()
    }
""",
    """    onTriggered: {
      if (!root.actionKind) return
      root.failureSsid = root.actionSsid
      root.failureKind = root.actionKind
      root.failureTimedOut = true
      root.failureValidationStderr = ""
      root.actionSsid = ""
      root.actionKind = ""
      root.refresh()
    }
""",
    "Panel timeout uses structured failure state",
)

# --- #24571: keyed ListView model and cursor-following Connections ---
replace(
    """        model: root.wifiStationAvailable ? root.wifiNetworks : []
        currentIndex: root.selectedIndex
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
""",
    """        // Keyed rows, so a scan only adds, moves and removes the networks that
        // changed. A plain array would rebuild every row, prompt included.
        model: ScriptModel {
          objectProp: "ssid"
          values: root.wifiStationAvailable ? root.wifiNetworks : []
        }
        // The panel keeps the cursor. ListView's own would move with every
        // row added above it, taking the scroll position and focus along.
        currentIndex: -1

        // Scroll to the cursor when the user moves it, not when a scan does.
        Connections {
          target: root
          function onSelectedIndexChanged() {
            if (!root.wifiRowsUpdating && root.selectedIndex >= 0) networkList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
          }
          // A failed connect can reopen the prompt on a row scrolled away.
          function onPasswordSsidChanged() {
            var index = root.passwordSsid !== "" ? root.wifiIndexForSsid(root.passwordSsid) : -1
            if (index >= 0) networkList.positionViewAtIndex(index, ListView.Contain)
          }
        }
""",
    "Panel keyed ScriptModel and cursor scroll hooks",
)

replace(
    """            PanelSectionHeader {
              visible: sectionTitle !== ""
              text: sectionTitle
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              height: visible ? implicitHeight : 0
            }
""",
    """            PanelSectionHeader {
              visible: sectionTitle !== ""
              text: sectionTitle
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
            }
""",
    "Panel section header natural height",
)

# --- #25365: enterprise-aware reprompt on NetworkManager failure ---
replace(
    """        root.failNetworkAction(root.networkForSsid(row.net.ssid), reason)
        if (ours && root.shouldRepromptPassphrase(reason, row.requiresCredentials)) root.openPasswordPrompt(row.net.ssid)
""",
    """        root.failNetworkAction(root.networkForSsid(row.net.ssid), reason)
        if (ours && root.shouldRepromptPassphrase(reason, row.requiresCredentials, root.isEnterpriseSecurity(row.net.security))) root.openPasswordPrompt(row.net.ssid)
""",
    "Panel row failure reprompt passes enterprise flag",
)

replace(
    """      onContainsMouseChanged: if (containsMouse) { root.cursorActive = true; root.focusSection = "wifi"; root.selectedIndex = row.index; root.wifiActionFocused = false }
""",
    """      onContainsMouseChanged: if (containsMouse) root.hoverWifiRow(row.index, false)
""",
    "Panel row hover uses hoverWifiRow",
)

replace(
    """          onContainsMouseChanged: if (containsMouse) { root.cursorActive = true; root.focusSection = "wifi"; root.selectedIndex = row.index; root.wifiActionFocused = true }
""",
    """          onContainsMouseChanged: if (containsMouse) root.hoverWifiRow(row.index, true)
""",
    "Panel forget hover uses hoverWifiRow",
)

replace(
    """          // Signal strength is conveyed by the wifi-bars icon and the
          // right-edge glyph/buttons carry protection or forget affordances,
          // so the second line only carries action status (Connecting…,
          // Connected, Failed, etc.). Collapses to zero height when empty
          // so rows without status keep a tight one-line look.
          text: row.statusText
          visible: row.statusText !== ""
          height: visible ? implicitHeight : 0
""",
    """          // Signal strength is conveyed by the wifi-bars icon and the
          // right-edge glyph/buttons carry protection or forget affordances,
          // so the second line only carries action status (Connecting…,
          // Connected, Failed, etc.). The column skips it when empty, so
          // rows without status keep a tight one-line look.
          text: row.statusText
          visible: row.statusText !== ""
""",
    "Panel row status natural height",
)

# --- #22937: validation stderr reset and wrapped status text ---
replace(
    """      onTriggered: {
        root.failureSsid = ""
        root.failureReason = ""
        pwField.forceActiveFocus()
      }
""",
    """      onTriggered: {
        root.failureSsid = ""
        root.failureTimedOut = false
        root.failureValidationStderr = ""
        pwField.forceActiveFocus()
      }
""",
    "Panel row failure timer clears structured state",
)

replace(
    """          text: row.isFailed ? root.failureReason : Commons.I18n.t("network.connecting")
          color: row.isFailed ? root.bar.urgent : root.bar.foreground
""",
    """          text: row.isFailed ? root.failureReason : Commons.I18n.t("network.connecting")
          wrapMode: Text.WordWrap
          leftPadding: Style.space(4)
          rightPadding: Style.space(4)
          color: row.isFailed ? root.bar.urgent : root.bar.foreground
""",
    "Panel status text wraps validation messages",
)

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)

print("network Panel.qml: %d edits applied" % changed)
