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


SERVICE = "shell/plugins/notifications/Service.qml"
DELIVERY = "shell/plugins/notifications/Delivery.js"

# Upstream #23447: pin the notification deck to one display via shell.json.
edit(DELIVERY,
     """  return {
    top: (position === "top" ? bar : 0) + edge,
    right: (position === "right" ? bar : 0) + edge
  }
}
""",
     """  return {
    top: (position === "top" ? bar : 0) + edge,
    right: (position === "right" ? bar : 0) + edge
  }
}

// The connected output a `notifications.display` setting names, or "" for none
// (unset, or not connected right now). `outputs` is [{ name, model, description }]
// (the connector, the monitor model, Hyprland's description). Connectors change
// with the cable and the port, so an output can also be named by its model or
// description; the first match wins, in this order: the connector, the whole
// description, the model or part of the description. Case is ignored except
// for the connector.
function pinnedDisplay(outputs, wanted) {
  var want = typeof wanted === "string" ? wanted.trim() : ""
  if (!want || !Array.isArray(outputs)) return ""
  var lower = want.toLowerCase()
  var passes = [
    function(o) { return String(o.name) === want },
    function(o) { return String(o.description || "").toLowerCase() === lower },
    function(o) {
      return String(o.model || "").toLowerCase() === lower
        || String(o.description || "").toLowerCase().indexOf(lower) >= 0
    }
  ]
  for (var p = 0; p < passes.length; p++)
    for (var i = 0; i < outputs.length; i++)
      if (outputs[i] && outputs[i].name && passes[p](outputs[i])) return String(outputs[i].name)
  return ""
}
""",
     "Delivery.pinnedDisplay")

edit(SERVICE,
     """  // A new deck lands on the focused output and stays there until it empties.
  property string deckDisplayName: ""
  readonly property var displayNames: Quickshell.screens.map(function(screen) { return screen.name })
  readonly property string focusedDisplayName: {
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    return displayNames.indexOf(name) >= 0 ? name : (displayNames[0] || "")
  }
  readonly property string targetDisplayName: displayNames.indexOf(deckDisplayName) >= 0 ? deckDisplayName : focusedDisplayName
  onDisplayNamesChanged: {
    if (deckDisplayName && displayNames.indexOf(deckDisplayName) < 0)
      deckDisplayName = focusedDisplayName
  }
  function pinDeckDisplay() {
    if (toasts.count === 0) deckDisplayName = focusedDisplayName
  }
""",
     """  // A new deck lands on the configured output (`notifications.display` in
  // shell.json) when it is connected, else on the focused output, and stays
  // there until it empties.
  property string deckDisplayName: ""
  readonly property var displayNames: Quickshell.screens.map(function(screen) { return screen.name })
  readonly property var notificationsConfig: shell && shell.shellConfig && Util.isPlainObject(shell.shellConfig.notifications)
    ? shell.shellConfig.notifications : ({})
  // What Hyprland calls an output, e.g. "Dell Inc. DELL S3425DW 5L0QR44": the text of a `desc:` monitor rule.
  function outputDescription(name) {
    var monitors = Hyprland.monitors ? Hyprland.monitors.values : []
    for (var i = 0; i < monitors.length; i++)
      if (monitors[i].name === name) return String(monitors[i].description || "")
    return ""
  }
  readonly property string pinnedDisplayName: Delivery.pinnedDisplay(Quickshell.screens.map(function(screen) {
    return { name: String(screen.name), model: String(screen.model || ""), description: service.outputDescription(screen.name) }
  }), notificationsConfig.display)
  readonly property string focusedDisplayName: {
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    return displayNames.indexOf(name) >= 0 ? name : (displayNames[0] || "")
  }
  readonly property string preferredDisplayName: pinnedDisplayName || focusedDisplayName
  readonly property string targetDisplayName: displayNames.indexOf(deckDisplayName) >= 0 ? deckDisplayName : preferredDisplayName
  onDisplayNamesChanged: {
    if (deckDisplayName && displayNames.indexOf(deckDisplayName) < 0)
      deckDisplayName = preferredDisplayName
  }
  function pinDeckDisplay() {
    if (toasts.count === 0) deckDisplayName = preferredDisplayName
  }
""",
     "notifications follow a pinned display")

edit(SERVICE,
     "        displays: service.displayNames, focusedDisplay: service.focusedDisplayName,\n",
     "        displays: service.displayNames, focusedDisplay: service.focusedDisplayName, pinnedDisplay: service.pinnedDisplayName,\n",
     "status reports the pinned display")

print("pinned notification display: %d edits applied" % changed)
