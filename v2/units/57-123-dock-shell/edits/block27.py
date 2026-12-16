import sys

root = sys.argv[1]
fp = root + "/shell/plugins/dock/AppGrid.qml"

# Upstream #23213: a MouseArea with preventStealing ate touch/pen scrolling.
# Pointer handlers split the jobs: hover selects, mouse drag reorders, tap
# launches, and touch/pen drags stay with the scrolling grid.
OLD = """              readonly property bool selected: index === root.selectedIndex
              property point pressPoint
              // A press that wanders is a drag in the making, not a click.
              property bool moved
"""
NEW = """              readonly property bool selected: index === root.selectedIndex
"""

OLD_HANDLER = """              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                // The grid would otherwise take a dragging press for a scroll.
                preventStealing: true
                onContainsMouseChanged: if (containsMouse && !root.dragging) root.selectedIndex = cell.index
                onPressed: function(event) {
                  cell.moved = false
                  cell.pressPoint = Qt.point(event.x, event.y)
                }
                onPositionChanged: function(event) {
                  if (!(pressedButtons & Qt.LeftButton)) return
                  if (!cell.moved && Math.hypot(event.x - cell.pressPoint.x, event.y - cell.pressPoint.y) > Style.space(4)) cell.moved = true
                  if (cell.moved) root.dragTo(cell.modelData, cell.mapToItem(panel.contentItem, event.x, event.y))
                }
                onReleased: function(event) {
                  if (root.dragging && event.button === Qt.LeftButton) root.dropDrag()
                }
                onCanceled: if (root.dragging) root.close()
                onClicked: function(event) {
                  if (cell.moved) return
                  if (event.button === Qt.RightButton) {
                    root.openMenu(cell.modelData, cell.mapToItem(panel.contentItem, event.x, event.y))
                    return
                  }
                  root.menuEntry = null
                  root.launch(cell.index)
                }
              }
"""
NEW_HANDLER = """              HoverHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                cursorShape: Qt.PointingHandCursor
                onHoveredChanged: if (hovered && !root.dragging && !root.menuEntry) root.selectedIndex = cell.index
              }

              DragHandler {
                // Touch and pen drags belong to the scrolling grid.
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                target: null
                grabPermissions: PointerHandler.CanTakeOverFromItems

                function moveTo(point) {
                  root.dragTo(cell.modelData, panel.contentItem.mapFromItem(null, point.x, point.y))
                }

                onCentroidChanged: if (active) moveTo(centroid.scenePosition)
                onGrabChanged: function(transition, point) {
                  if (transition === PointerDevice.GrabExclusive) moveTo(point.scenePosition)
                  else if (transition === PointerDevice.UngrabExclusive && root.dragging) root.dropDrag()
                  else if (transition === PointerDevice.CancelGrabExclusive && root.dragging) root.close()
                }
              }

              TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onTapped: function(point, button) {
                  root.selectedIndex = cell.index
                  if (button === Qt.RightButton) {
                    root.openMenu(cell.modelData, panel.contentItem.mapFromItem(null, point.scenePosition.x, point.scenePosition.y))
                    return
                  }
                  root.menuEntry = null
                  root.launch(cell.index)
                }
              }
"""

with open(fp) as f:
    s = f.read()
changed = 0
for old, new, label in ((OLD, NEW, "drop the press-tracking properties"),
                       (OLD_HANDLER, NEW_HANDLER, "pointer handlers keep touch scrolling")):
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
print("app grid touch scroll: %d edits applied" % changed)
