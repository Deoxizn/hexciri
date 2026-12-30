import sys

root = sys.argv[1]
fp = root + "/shell/plugins/panels/network/Model.js"

with open(fp, encoding="utf-8") as f:
    s = f.read()

changed = 0


def replace(old, new, label):
    global s, changed
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        sys.exit("ERROR: anchor occurs %d times, want 1: %s" % (s.count(old), label))
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)


# #24571: live signal key + pinned-row sort that keeps section membership
# while a passphrase prompt is open.
replace(
    """// `held` is the list on screen, passed while a passphrase is being typed: its
// rows keep their place and their last signal reading, so a scan doesn't
// reshuffle the list (or rebuild it over a signal wobble) under the prompt.
// New networks slot in by signal after them; connected and known still lead,
// so the section headers stay right.
function sortWifiRows(rows, held) {
  var nets = Array.isArray(rows) ? rows.slice() : []
  // No prototype, so an SSID like "hasOwnProperty" is just a key.
  var place = Object.create(null)
  var heldList = Array.isArray(held) ? held : []
  for (var i = 0; i < heldList.length; i++) {
    if (heldList[i]) place[heldList[i].ssid] = i
  }
  nets = nets.map(function(row) {
    if (!(row.ssid in place)) return row
    var copy = {}
    for (var key in row) copy[key] = row[key]
    copy.signal = heldList[place[row.ssid]].signal
    return copy
  })
  nets.sort(function(a, b) {
    if (a.connected !== b.connected) return a.connected ? -1 : 1
    if (a.known !== b.known) return a.known ? -1 : 1
    var aHeld = a.ssid in place
    var bHeld = b.ssid in place
    if (aHeld !== bHeld) return aHeld ? -1 : 1
    if (aHeld) return place[a.ssid] - place[b.ssid]
    return b.signal - a.signal
  })
  return nets
}
""",
    """// The signal of every listed network as one comparable value: a reading can
// change without the list or any state doing so. `barsOnly` leaves out changes
// too small to show.
function wifiSignalKey(networks, barsOnly) {
  var list = networks || []
  var keys = []
  for (var i = 0; i < list.length; i++) {
    var signal = list[i] ? Math.round((list[i].signalStrength || 0) * 100) : 0
    keys.push(barsOnly ? wifiIconFor(signal) : signal)
  }
  return keys.join(" ")
}

// `held` is the list on screen, passed once its order should stop following
// the signal: its rows keep their place, so a scan doesn't reshuffle the list
// under the pointer or a passphrase prompt. New networks slot in by signal
// after them; connected and known still lead, so the section headers stay right.
// When `pinnedSsid` is set, the rows up to and including it keep their exact
// slots and section membership while refreshing signal live, and every other
// network stays below it until the prompt closes.
function sortWifiRows(rows, held, pinnedSsid) {
  var nets = Array.isArray(rows) ? rows.slice() : []
  var heldList = Array.isArray(held) ? held : []
  // No prototype, so an SSID like "hasOwnProperty" is just a key.
  var place = Object.create(null)
  for (var i = 0; i < heldList.length; i++) {
    if (heldList[i]) place[heldList[i].ssid] = i
  }
  var prefix = []
  if (pinnedSsid && pinnedSsid in place) {
    prefix = heldList.slice(0, place[pinnedSsid] + 1)
    nets = nets.filter(function(row) {
      var index = place[row.ssid]
      if (index === undefined || index >= prefix.length) return true

      // Keep the slot and heading, but let clicks and status labels use the live row.
      var prev = prefix[index]
      prefix[index] = Object.assign({}, row, { sectionKnown: prev.sectionKnown ?? prev.known })
      return false
    })
  }
  nets.sort(function(a, b) {
    if (a.connected !== b.connected) return a.connected ? -1 : 1
    if (a.known !== b.known) return a.known ? -1 : 1
    var aHeld = a.ssid in place
    var bHeld = b.ssid in place
    if (aHeld !== bHeld) return aHeld ? -1 : 1
    if (aHeld) return place[a.ssid] - place[b.ssid]
    return b.signal - a.signal
  })
  return prefix.concat(nets)
}
""",
    "Model wifiSignalKey and pinned sortWifiRows (#24571)",
)

replace(
    """  if (net.known && index === 0) return t("network.knownNetworks", "KNOWN NETWORKS")
  if (!net.known && (index === 0 || (networks[index - 1] && networks[index - 1].known))) return t("network.otherNetworks", "OTHER NETWORKS")
  return ""
""",
    """  function inKnownSection(row) { return row.sectionKnown ?? row.known }
  if (inKnownSection(net) && index === 0) return t("network.knownNetworks", "KNOWN NETWORKS")
  if (!inKnownSection(net)) {
    for (var i = 0; i < index; i++) {
      if (networks[i] && !inKnownSection(networks[i])) return ""
    }
    return t("network.otherNetworks", "OTHER NETWORKS")
  }
  return ""
""",
    "Model wifiSectionTitle honors pinned sectionKnown (#24571)",
)

# #22937: map hexciri-network-wifi credential validation stderr to readable text.
replace(
    """function canForgetNetwork(network) {
  return !!(network && network.known && !network.connected)
}

// The password arrives on stdin""",
    """function canForgetNetwork(network) {
  return !!(network && network.known && !network.connected)
}

function wifiCredentialValidationError(stderr, tr) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  switch (stderr) {
    case "hexciri-network-wifi: passphrase cannot be empty":
      return t("network.passphraseRequired", "Passphrase required")
    case "hexciri-network-wifi: passphrase cannot contain newlines":
      return t("network.passwordLineBreaks", "Password cannot contain line breaks")
    case "hexciri-network-wifi: Wi-Fi passphrase must be 8-63 characters (or 64 hex characters)":
      return t("network.passphraseLength", "Use 8–63 characters or 64 hex digits")
    default:
      return ""
  }
}

// The password arrives on stdin""",
    "Model wifiCredentialValidationError (#22937)",
)

# #25365: WPA3/SAE wrong passphrase can surface as WifiNetworkLost; reprompt
# personal networks there, not enterprise ones.
replace(
    """// Whether a failed connect should reopen the passphrase prompt. NoSecrets
// means credentials are missing only for a network that actually uses them.
// An auth timeout on such a network means the saved passphrase is wrong (the
// same profile a first failed attempt leaves behind as "known"), so the user
// needs a chance to re-enter it -- connectWithPsk overwrites the stored PSK on
// submit.
function shouldRepromptPassphrase(reason, needsCredentials, reasons) {
  var r = reasons || {}
  if (!needsCredentials) return false
  return reason === r.NoSecrets || reason === r.WifiAuthTimeout
}
""",
    """// Whether a failed connect should reopen the passphrase prompt. NoSecrets
// means credentials are missing only for a network that actually uses them.
// An auth timeout means the saved passphrase is wrong, and on personal
// WPA3/SAE a wrong passphrase can fail before association and reach
// NetworkManager as WifiNetworkLost ("ssid-not-found"), so reprompt there too
// -- hexciri-network-wifi overwrites the stored PSK on submit. Enterprise
// profiles are excluded from WifiNetworkLost so out-of-range failures do not
// prompt to create a new PEAP profile.
function shouldRepromptPassphrase(reason, needsCredentials, reasons, isEnterprise) {
  var r = reasons || {}
  if (!needsCredentials) return false
  if (reason === r.NoSecrets || reason === r.WifiAuthTimeout) return true
  return !isEnterprise && reason === r.WifiNetworkLost
}
""",
    "Model shouldRepromptPassphrase handles WifiNetworkLost (#25365)",
)

replace(
    """    wifiStateKey: wifiStateKey,
    sortWifiRows: sortWifiRows,
""",
    """    wifiStateKey: wifiStateKey,
    wifiSignalKey: wifiSignalKey,
    sortWifiRows: sortWifiRows,
""",
    "Model exports wifiSignalKey (#24571)",
)

replace(
    """    canForgetNetwork: canForgetNetwork,
    enterpriseConnectScript: enterpriseConnectScript,
""",
    """    canForgetNetwork: canForgetNetwork,
    wifiCredentialValidationError: wifiCredentialValidationError,
    enterpriseConnectScript: enterpriseConnectScript,
""",
    "Model exports wifiCredentialValidationError (#22937)",
)

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)

print("network Model.js: %d edits applied" % changed)
