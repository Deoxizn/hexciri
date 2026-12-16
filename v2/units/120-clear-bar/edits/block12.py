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


BAR = "shell/plugins/bar/Bar.qml"
MODEL = "shell/plugins/bar/BarModel.js"
API = "shell/Ui/PluginBarApi.qml"

# --- #23221: a panel in a left/right section aligns to that end of the bar ---
edit(MODEL,
     """// The edge the widget at `index` of the `count` in a section grows from: the
""",
     """// Which end of the bar a panel's section aligns to: "start" for left (and a
// tray sitting there), "end" for right (and a tray sitting there), or "" for
// center sections whose cards anchor under their own icon.
function popoutAlign(region, trayHostRegion) {
  var name = String(region === "tray" ? (trayHostRegion || "") : (region || ""))
  if (name === "left") return "start"
  if (name === "right") return "end"
  return ""
}

// The edge the widget at `index` of the `count` in a section grows from: the
""",
     "BarModel.popoutAlign")

edit(MODEL,
     """    navigationRegions: navigationRegions,
""",
     """    navigationRegions: navigationRegions,
    popoutAlign: popoutAlign,
""",
     "BarModel exports popoutAlign")

edit(BAR,
     """  function popoutSectionOf(owner) {
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.activeItem === owner) return BarModel.navigationRegions(slot.region).join(" ")
    }
    return ""
  }
""",
     """  function popoutSectionOf(owner) {
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.activeItem === owner) return BarModel.navigationRegions(slot.region).join(" ")
    }
    return ""
  }

  function popoutAlignOf(owner) {
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.activeItem === owner) return BarModel.popoutAlign(slot.region, slot.trayHostRegion)
    }
    return ""
  }
""",
     "Bar.popoutAlignOf")

edit(BAR,
     """      _popoutCardFor: function(owner) { return root.popoutCardFor(owner) },
""",
     """      _popoutCardFor: function(owner) { return root.popoutCardFor(owner) },
      _popoutAlignOf: function(owner) { return root.popoutAlignOf(owner) },
""",
     "Bar wires popoutAlignOf into the plugin API")

edit(BAR,
     """    // The widgets the list shows, by their keys (root.layoutWidgets).
    property var keys: []
    property string region: ""
""",
     """    // The widgets the list shows, by their keys (root.layoutWidgets).
    property var keys: []
    property string region: ""
    property string trayHostRegion: ""
""",
     "ModuleList knows the tray's host region")

edit(BAR,
     """            widgetKey: modelData.key
            region: moduleListRoot.region
""",
     """            widgetKey: modelData.key
            region: moduleListRoot.region
            trayHostRegion: moduleListRoot.trayHostRegion
""",
     "ModuleSlot receives the tray's host region")

edit(BAR,
     """    property string widgetKey: ""
    property string region: ""
    property string fixedEdge: "center"
""",
     """    property string widgetKey: ""
    property string region: ""
    property string trayHostRegion: ""
    property string fixedEdge: "center"
""",
     "ModuleSlot carries the tray's host region")

edit(BAR,
     """    Binding { target: traySectionLoader.item; property: "pool"; value: slot.pool }
""",
     """    Binding { target: traySectionLoader.item; property: "pool"; value: slot.pool }
    Binding { target: traySectionLoader.item; property: "trayHostRegion"; value: slot.region }
""",
     "tray section passes its host region")

edit(API,
     """  property var _popoutCardFor: null
""",
     """  property var _popoutCardFor: null
  property var _popoutAlignOf: null
""",
     "PluginBarApi stores popoutAlignOf")

edit(API,
     """  // Where the last panel's card stood, if it was in this owner's section.
  function popoutCardFor(owner) {
    return _popoutCardFor ? _popoutCardFor(owner) : null
  }
""",
     """  // Where the last panel's card stood, if it was in this owner's section.
  function popoutCardFor(owner) {
    return _popoutCardFor ? _popoutCardFor(owner) : null
  }

  function popoutAlignOf(owner) {
    return _popoutAlignOf ? _popoutAlignOf(owner) : ""
  }
""",
     "PluginBarApi.popoutAlignOf")

# --- #23371: the tray drawer stays open while a closing card fades ---
edit(BAR,
     """  // Reported by the open panel. Only a screen name and four numbers are kept,
  // whoever reports them; the section comes from the bar's own layout.
  function notePopoutCard(card) {
    popoutCard = card ? { screen: String(card.screen || ""), section: popoutSectionOf(activePopout),
""",
     """  // Reported by the open panel. Only a screen name and four numbers are kept,
  // whoever reports them; the owner and section are the bar's own.
  function notePopoutCard(card, closingOwner) {
    if (!card && closingOwner && (!popoutCard || popoutCard.owner !== closingOwner)) return
    popoutCard = card ? { owner: activePopout, screen: String(card.screen || ""), section: popoutSectionOf(activePopout),
""",
     "notePopoutCard keeps the closing owner")

edit(BAR,
     """  // An open panel from a widget in the tray section keeps the tray's drawer
  // open, so the panel's widget stays on screen under it.
  readonly property bool traySectionPopoutOpen: {
    var owner = activePopout
""",
     """  // An open panel from a widget in the tray section keeps the tray's drawer
  // open, so the panel's widget stays on screen under it, until its card has
  // faded out.
  readonly property bool traySectionPopoutOpen: {
    var owner = activePopout || (popoutCard ? popoutCard.owner : null)
""",
     "tray drawer follows the closing card")

edit(BAR,
     """      _notePopoutCard: function(card) { root.notePopoutCard(card) },
""",
     """      _notePopoutCard: function(card, closingOwner) { root.notePopoutCard(card, closingOwner) },
""",
     "Bar forwards the closing owner")

edit(API,
     """  function notePopoutCard(card) {
    if (_notePopoutCard) _notePopoutCard(card)
  }
""",
     """  function notePopoutCard(card, closingOwner) {
    if (_notePopoutCard) _notePopoutCard(card, closingOwner)
  }
""",
     "PluginBarApi forwards the closing owner")

print("bar popout alignment and tray hold: %d edits applied" % changed)
