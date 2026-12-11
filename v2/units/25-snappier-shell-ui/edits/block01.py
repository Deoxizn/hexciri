import sys

# Upstream #22707 (2026-12-11): World Clock reorder without visual jank.
# Rows are keyed by city in a ListModel and moved in place, so a reorder keeps
# each delegate (hover state, daylight markers) instead of rebuilding it.
# Drag preview offsets clear without easing as the layout takes over, and
# duplicate cities get distinct keys. Unit 25 owns general shell UI behavior;
# no other unit touches elsewhen.
root = sys.argv[1]
base = root + "/shell/plugins/panels/elsewhen"


def edit(rel, pairs, markers=()):
    fp = base + "/" + rel
    try:
        with open(fp, encoding="utf-8") as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping #22707 for it" % fp)
        return True
    n = 0
    for old, new, label in pairs:
        if new in s and old not in s:
            continue
        if s.count(old) != 1:
            print("ERROR: %s anchor for %s occurs %d times, want exactly 1"
                  % (rel, label, s.count(old)), file=sys.stderr)
            return False
        s = s.replace(old, new, 1)
        n += 1
    if n:
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s)
        print("patched: %s (#22707, %d edits)" % (rel, n))
    else:
        print("%s #22707: already present, skipping" % rel)
    for m in markers:
        if m not in s:
            print("ERROR: %s marker %r missing after edit" % (rel, m), file=sys.stderr)
            return False
    return True


ok = edit("Model.js", [
    ("""function factsKey(zone) {
  return String(zone.label) + "|" + String(zone.id)
}
""",
     """function factsKey(zone) {
  return String(zone.label) + "|" + String(zone.id)
}

// One key per row: `label|zone`, numbered from the second copy on, so a city
// saved twice still gets a row of its own.
function rowKeys(zones) {
  var seen = {}
  return zones.map(function(zone) {
    var key = factsKey(zone)
    seen[key] = (seen[key] || 0) + 1
    return seen[key] > 1 ? key + "#" + seen[key] : key
  })
}
""", "rowKeys helper"),
    ("""    factsKey: factsKey,
""",
     """    factsKey: factsKey,
    rowKeys: rowKeys,
""", "rowKeys export"),
], ["function rowKeys(zones)", "rowKeys: rowKeys"])

ok = ok and edit("Panel.qml", [
    ("""  readonly property var zoneIds: zones.map(function(z) { return z.id })
""",
     """  readonly property var zoneIds: zones.map(function(z) { return z.id })
  readonly property var rowKeys: Model.rowKeys(zones)

  // The rows' model, keyed by city and kept in step with zones by moves,
  // inserts and removals, never a reset: a reorder moves each row's delegate
  // instead of rebuilding it, so nothing on the row starts over.
  ListModel { id: rowModel }
  onRowKeysChanged: syncRowModel()
  function syncRowModel() {
    var keys = rowKeys
    for (var i = rowModel.count - 1; i >= 0; i--)
      if (keys.indexOf(rowModel.get(i).key) < 0) rowModel.remove(i)
    for (var j = 0; j < keys.length; j++) {
      var at = -1
      for (var k = j; k < rowModel.count; k++)
        if (rowModel.get(k).key === keys[j]) { at = k; break }
      if (at < 0) rowModel.insert(j, { key: keys[j] })
      else if (at !== j) rowModel.move(at, j, 1)
    }
  }
""", "keyed row model"),
    ("""  function commitRowDrag() {
    if (dragIndex >= 0 && dragTarget >= 0 && dragTarget !== dragIndex)
      persistSettings({ cities: Model.serializeCities(Model.moveZone(zones, dragIndex, dragTarget)), zones: undefined })
    cancelRowDrag()
  }
""",
     """  // The dropped row is already drawn in its new slot, so the shifts clear
  // in the same instant the order lands, without easing.
  property bool landingRowDrag: false
  function commitRowDrag() {
    var from = dragIndex
    var to = dragTarget
    landingRowDrag = true
    cancelRowDrag()
    if (from >= 0 && to >= 0 && to !== from)
      persistSettings({ cities: Model.serializeCities(Model.moveZone(zones, from, to)), zones: undefined })
    landingRowDrag = false
  }
""", "commit without easing"),
    ("""  Component.onCompleted: refresh()
""",
     """  Component.onCompleted: {
    syncRowModel()
    refresh()
  }
""", "seed row model"),
    ("""                  // The zone list, not clockRows: that ticks, and would
                  // rebuild every delegate mid-drag.
                  Repeater {
                    id: cityRows
                    model: root.zones
""",
     """                  // Keyed rows, not clockRows: that ticks, and would
                  // rebuild every delegate mid-drag.
                  Repeater {
                    id: cityRows
                    model: rowModel
""", "repeater uses the keyed model"),
], ["ListModel { id: rowModel }", "property bool landingRowDrag: false", "model: rowModel"])

# CityRow: key-based slot, then every row.index reference.
pairs = [
    ("""  required property var modelData
  required property int index
""",
     """  required property string key
  // The city's place in the list, found by key so the row reads its own city
  // even in the moment between the order changing and the row moving.
  readonly property int slot: panel.rowKeys.indexOf(key)
  readonly property var modelData: panel.zones[slot] || ({ label: "", id: "" })
""", "key-based row"),
    ("  readonly property var rowData: panel.clockRows[index]\n",
     "  readonly property var rowData: panel.clockRows[slot]\n", "clock row by slot"),
    ("  readonly property bool dragged: panel.dragIndex === index\n",
     "  readonly property bool dragged: panel.dragIndex === slot\n", "drag index by slot"),
    ("  readonly property bool editingPeople: panel.peopleEditIndex === index\n",
     "  readonly property bool editingPeople: panel.peopleEditIndex === slot\n", "people edit by slot"),
    ("  readonly property bool picked: panel.focusIndex === index && !panel.addSelected\n",
     "  readonly property bool picked: panel.focusIndex === slot && !panel.addSelected\n", "focus by slot"),
    ("        enabled: !row.dragged\n",
     "        enabled: !row.dragged && !row.panel.landingRowDrag\n", "no easing while landing"),
]
ok = ok and edit("CityRow.qml", pairs, ["readonly property int slot", "!row.panel.landingRowDrag"])

# Remaining row.index uses all become row.slot.
fp = base + "/CityRow.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()
if "row.index" in s:
    s = s.replace("row.index", "row.slot")
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: CityRow.qml all row.index -> row.slot")
if "row.index" in s:
    ok = False
    print("ERROR: CityRow.qml still has row.index after the edit", file=sys.stderr)

if not ok:
    sys.exit(1)
