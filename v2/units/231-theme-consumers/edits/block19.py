#!/usr/bin/env python3
"""Unit 231 block19: Upstream #26086 — close notification deck when pointer is left on it."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "shell/plugins/notifications/Service.qml"
raw = p.read_text(encoding="utf-8")
sentinel = "id: pointerIdle"
if sentinel in raw:
    print("shell/plugins/notifications/Service.qml: already patched (#26086), skipping")
    raise SystemExit(0)

pairs = [
    (
        "  property bool pointerIn: false",
        """  property bool pointerIn: false
  property bool pointerParked: false""",
    ),
    (
        """  function pointerEntered(deckKey) {""",
        """  // A pointer left on the deck must not hold it open for good.
  Timer {
    id: pointerIdle
    interval: 30000
    running: service.expanded && service.pointerIn && !service.keyboardMode
    onTriggered: service.pointerWentIdle()
  }

  function pointerWentIdle() {
    pointerParked = true
    pointerIn = false
    hoverKey = ""
    collapseGrace.triggered()
  }

  function pointerEntered(deckKey) {""",
    ),
    (
        """            // The cards cannot see hover under this region, so they are told.
            function hoverAt(x, y) {""",
        """            property point lastPointerPosition: Qt.point(-1, -1)

            function pointerMoved(x, y) {
              var point = mapToItem(null, x, y)
              if (point.x === lastPointerPosition.x && point.y === lastPointerPosition.y) return !service.pointerParked
              lastPointerPosition = point
              service.pointerParked = false
              if (pointerIdle.running) pointerIdle.restart()
              return true
            }

            // The cards cannot see hover under this region, so they are told.
            function hoverAt(x, y) {
              if (service.pointerParked) return""",
    ),
    (
        """            onContainsMouseChanged: {
              service.pointerIn = containsMouse""",
        """            onContainsMouseChanged: {
              if (containsMouse && !pointerMoved(mouseX, mouseY)) return
              service.pointerIn = containsMouse""",
    ),
    (
        """            onPositionChanged: function(mouse) {
              hoverAt(mouse.x, mouse.y)""",
        """            onPositionChanged: function(mouse) {
              if (!pointerMoved(mouse.x, mouse.y)) return
              service.pointerIn = containsMouse
              hoverAt(mouse.x, mouse.y)""",
    ),
]

for old, new in pairs:
    if raw.count(old) != 1:
        raise SystemExit(f"notifications/Service.qml: expected 1 match, got {raw.count(old)}:\n{old}")
    raw = raw.replace(old, new, 1)

p.write_text(raw, encoding="utf-8")
print("patched: shell/plugins/notifications/Service.qml (#26086)")
