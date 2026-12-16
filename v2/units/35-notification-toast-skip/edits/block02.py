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
TOAST = "shell/plugins/notifications/Toast.qml"

# Upstream #22980: leaving the bottom edge must not hide the front card's
# actions during the collapse grace period, which made the deck jump.
edit(SERVICE,
     """  function pointerLeft() { collapseGrace.restart() }
""",
     """  function pointerLeft() { collapseGrace.restart() }

  // The deck stays open briefly after pointer exit. Keep the front buttons
  // in place through that grace period so the bottom edge cannot retreat.
  function showActions(front, deckOpen, hovered) {
    return deckOpen && (pointerIn || keyboardMode) ? hovered : front
  }
""",
     "notifications: showActions through the grace period")

edit(SERVICE,
     """            id: hoverArea
            z: 5000
            anchors.fill: parent
            anchors.margins: -Style.space(4)
""",
     """            id: hoverArea
            z: 5000
            // Match the input mask exactly. Hit testing uses deck coordinates.
            anchors.fill: parent
""",
     "notifications: hover area matches the input mask")

edit(SERVICE,
     """              hovered: service.keyboardMode ? service.keyboardKey === model.key : service.hoverKey === model.key
              selected: service.keyboardMode && service.keyboardKey === model.key
""",
     """              hovered: service.keyboardMode ? service.keyboardKey === model.key : service.hoverKey === model.key
              showActions: service.showActions(place.front, expanded, hovered)
              selected: service.keyboardMode && service.keyboardKey === model.key
""",
     "notifications: card decides its actions from the deck state")

edit(TOAST,
     """  property bool hovered: false
""",
     """  property bool hovered: false
  property bool showActions: place.front
""",
     "toast: actions are a property")

edit(TOAST,
     """      readonly property bool shown: card.allDeeds.length > 0 && (card.expanded ? card.hovered : card.place.front)
""",
     """      readonly property bool shown: card.allDeeds.length > 0 && card.showActions
""",
     "toast: actions follow showActions")

print("notification actions steady: %d edits applied" % changed)
