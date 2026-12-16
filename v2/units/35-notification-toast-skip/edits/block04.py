import sys

root = sys.argv[1]
fp = root + "/shell/plugins/notifications/Toast.qml"

# Upstream #23159: touch hold pauses expiry, and sideways/upward touch swipes
# dismiss while downward drags are left to the top-edge pull-down gesture.
INSERT = """  property var actions: []                   // what the sender put on the wire
  property real swipeOffsetX: 0
  property real swipeOffsetY: 0
  property string swipeAxis: ""
  readonly property bool fingerHeld: touchHold.active
  readonly property bool dragging: swipeHandler.active

  function updateSwipe(dx, dy) {
    if (swipeAxis === "") {
      if (Math.abs(dx) < 1 && Math.abs(dy) < 1) return
      if (Math.abs(dx) >= Math.abs(dy)) swipeAxis = "x"
      else if (dy < 0) swipeAxis = "y"
      else swipeAxis = "down"
    }
    if (swipeAxis === "x") {
      swipeOffsetX = dx
      swipeOffsetY = 0
    } else if (swipeAxis === "y") {
      swipeOffsetX = 0
      swipeOffsetY = Math.min(0, dy)
    } else {
      swipeOffsetX = 0
      swipeOffsetY = 0
    }
  }

  function resetSwipe() {
    swipeOffsetX = 0
    swipeOffsetY = 0
    swipeAxis = ""
  }

  transform: Translate { x: card.swipeOffsetX; y: card.swipeOffsetY }

  // A touchscreen has no hover: pause expiry while a finger rests on the card.
  // Keep the PointHandler in an overlay Item so sibling MouseAreas do not
  // starve it of touch events.
  Item {
    anchors.fill: parent
    z: 100
    PointHandler {
      id: touchHold
      target: null
      enabled: !card.place.hidden && !card.place.leaving
      acceptedDevices: PointerDevice.TouchScreen
    }
  }

  // Sideways or upward touch swipes dismiss the card; downward drags stay
  // untouched so top-edge pull-down gestures are not interfered with.
  DragHandler {
    id: swipeHandler
    target: null
    dragThreshold: Style.space(12)
    enabled: !card.place.hidden && !card.place.leaving
    acceptedDevices: PointerDevice.TouchScreen
    xAxis.enabled: true
    yAxis.enabled: true

    function syncSwipe() {
      card.updateSwipe(
        centroid.scenePosition.x - centroid.scenePressPosition.x,
        centroid.scenePosition.y - centroid.scenePressPosition.y
      )
    }

    onActiveTranslationChanged: if (active) syncSwipe()
    onActiveChanged: {
      if (active) {
        syncSwipe()
      } else {
        var dismiss = false
        if (enabled) {
          if (card.swipeAxis === "x")
            dismiss = Math.abs(card.swipeOffsetX) >= Math.min(Style.space(90), card.width * 0.25)
          else if (card.swipeAxis === "y")
            dismiss = -card.swipeOffsetY >= Math.min(Style.space(60), Math.max(Style.space(32), card.height * 0.35))
        }
        if (dismiss) {
          card.swipeAxis = ""
          card.dismissed()
        } else {
          card.resetSwipe()
        }
      }
    }
  }
"""

EDITS = [
    ("  property var actions: []                   // what the sender put on the wire\n", INSERT, "toast: touch hold and swipe handlers"),
    ("  readonly property bool ticking: Number(row.duration || 0) > 0 && !paused\n",
     "  readonly property bool ticking: Number(row.duration || 0) > 0 && !paused && !hovered && !fingerHeld && !dragging\n",
     "toast: hold, hover and drag pause expiry"),
    ("""  onArrivalChanged: {
    remaining = Number(row.duration || 0)
    thumb.failed = 0
""",
     """  onArrivalChanged: {
    remaining = Number(row.duration || 0)
    if (!dragging) resetSwipe()
    thumb.failed = 0
""",
     "toast: a replacement update resets the swipe"),
]

with open(fp) as f:
    s = f.read()
changed = 0
for old, new, label in EDITS:
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)
with open(fp, "w") as f:
    f.write(s)
print("toast touch hold and swipe: %d edits applied" % changed)
