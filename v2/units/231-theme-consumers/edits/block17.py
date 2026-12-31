#!/usr/bin/env python3
"""Unit 231 block17: Upstream #23968 — reanchor PopupCard, Bar, and Dock layer surfaces across orientation flips.

Unmaps BarMistPanel, BarPanel, and DockWindow briefly when flipping between
horizontal and vertical edges so Hyprland destroys the old layer surface
instead of receiving mismatched set_size/set_anchor on a live frame, gates
PopupCard/tooltip visibility and HyprlandFocusGrab on the anchor window being
mapped, and keeps an open dock context menu from dismissing during the remap.
(Adapted to fork BarPanel without upstream's notch-settle refactor.)
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#23968), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#23968)")


patch_file(
    "shell/Ui/PopupCard.qml",
    [
        (
            "  visible: open || card.opacity > 0",
            "  visible: (!anchorWindow || anchorWindow.visible) && (open || card.opacity > 0)",
        ),
        (
            "    active: root.open && root.triggerMode === \"click\"",
            "    active: root.open && root.triggerMode === \"click\" && (!root.anchorWindow || root.anchorWindow.visible)",
        ),
    ],
    "(!anchorWindow || anchorWindow.visible)",
)

patch_file(
    "shell/plugins/bar/Bar.qml",
    [
        (
            """    id: mistWindow

    readonly property int depth: root.mistDepthFor(screen)

    visible: root.requestedTransparent && !root.barHidden""",
            """    id: mistWindow

    readonly property int depth: root.mistDepthFor(screen)
    property string surfaceEdge: root.position
    readonly property bool surfaceVertical: surfaceEdge === "left" || surfaceEdge === "right"
    property bool reanchoring: false

    visible: !reanchoring && root.requestedTransparent && !root.barHidden""",
        ),
        (
            """    anchors {
      top: root.position === "top" || root.vertical
      bottom: root.position === "bottom" || root.vertical
      left: root.position === "left" || !root.vertical
      right: root.position === "right" || !root.vertical
    }

    implicitWidth: root.vertical ? depth : 0
    implicitHeight: root.vertical ? 0 : depth""",
            """    anchors {
      top: surfaceEdge === "top" || surfaceVertical
      bottom: surfaceEdge === "bottom" || surfaceVertical
      left: surfaceEdge === "left" || !surfaceVertical
      right: surfaceEdge === "right" || !surfaceVertical
    }

    implicitWidth: surfaceVertical ? depth : 0
    implicitHeight: surfaceVertical ? 0 : depth

    function syncSurfaceEdge() {
      var nextVertical = root.position === "left" || root.position === "right"
      var remapping = surfaceVertical !== nextVertical && visible
      if (remapping) reanchoring = true
      surfaceEdge = root.position
      if (remapping) reanchoring = false
    }

    onVisibleChanged: {
      if (reanchoring) return
      if (visible) syncSurfaceEdge()
      else surfaceEdge = Qt.binding(function() { return root.position })
    }

    Component.onCompleted: if (visible) surfaceEdge = root.position

    Connections {
      target: root
      function onPositionChanged() { if (mistWindow.visible) mistWindow.syncSurfaceEdge() }
    }""",
        ),
        (
            """    visible: cutoutWaitOver || !cutoutPending""",
            """    property string surfaceEdge: root.position
    readonly property bool surfaceVertical: surfaceEdge === "left" || surfaceEdge === "right"
    property bool reanchoring: false
    visible: !reanchoring && (cutoutWaitOver || !cutoutPending)""",
        ),
        (
            """    readonly property real parkDistance: root.vertical ? implicitWidth : implicitHeight
    margins {
      top: root.barHidden && root.position === "top" ? -barWindow.parkDistance : 0
      bottom: root.barHidden && root.position === "bottom" ? -barWindow.parkDistance : 0
      left: root.barHidden && root.position === "left" ? -barWindow.parkDistance : 0
      right: root.barHidden && root.position === "right" ? -barWindow.parkDistance : 0
    }

    anchors {
      top: root.position === "top" || root.vertical
      bottom: root.position === "bottom" || root.vertical
      left: root.position === "left" || !root.vertical
      right: root.position === "right" || !root.vertical
    }""",
            """    readonly property real parkDistance: surfaceVertical ? implicitWidth : implicitHeight
    margins {
      top: root.barHidden && surfaceEdge === "top" ? -barWindow.parkDistance : 0
      bottom: root.barHidden && surfaceEdge === "bottom" ? -barWindow.parkDistance : 0
      left: root.barHidden && surfaceEdge === "left" ? -barWindow.parkDistance : 0
      right: root.barHidden && surfaceEdge === "right" ? -barWindow.parkDistance : 0
    }

    anchors {
      top: surfaceEdge === "top" || surfaceVertical
      bottom: surfaceEdge === "bottom" || surfaceVertical
      left: surfaceEdge === "left" || !surfaceVertical
      right: surfaceEdge === "right" || !surfaceVertical
    }""",
        ),
        (
            """    Component.onCompleted: if (!cutoutPending) cutoutWaitOver = true""",
            """    // Flipping between horizontal and vertical edges switches which axis is
    // doubly anchored (size 0 in zwlr_layer_surface_v1). Unmapping across the
    // flip destroys the old surface so size and anchors commit together.
    function syncSurfaceEdge() {
      var nextVertical = root.position === "left" || root.position === "right"
      var remapping = surfaceVertical !== nextVertical && visible
      if (remapping) reanchoring = true
      surfaceEdge = root.position
      if (remapping) reanchoring = false
    }

    onVisibleChanged: {
      if (reanchoring) return
      if (visible) syncSurfaceEdge()
      else surfaceEdge = Qt.binding(function() { return root.position })
    }

    Component.onCompleted: {
      if (!cutoutPending) cutoutWaitOver = true
      if (visible) surfaceEdge = root.position
    }

    Connections {
      target: root
      function onPositionChanged() { if (barWindow.visible) barWindow.syncSurfaceEdge() }
    }""",
        ),
        (
            """    implicitWidth: root.vertical ? (screen ? screen.width : thickness) : 0
    implicitHeight: root.vertical ? 0 : (screen ? screen.height : thickness)""",
            """    implicitWidth: surfaceVertical ? (screen ? screen.width : thickness) : 0
    implicitHeight: surfaceVertical ? 0 : (screen ? screen.height : thickness)""",
        ),
        (
            """      visible: root.tooltipShown && root.tooltipTarget !== null && root.tooltipText !== "" && root.targetBelongsToWindow(root.tooltipTarget, barWindow)""",
            """      visible: barWindow.visible && root.tooltipShown && root.tooltipTarget !== null && root.tooltipText !== "" && root.targetBelongsToWindow(root.tooltipTarget, barWindow)""",
        ),
    ],
    "function syncSurfaceEdge()",
)

patch_file(
    "shell/plugins/dock/DockWindow.qml",
    [
        (
            "  visible: window.present",
            """  property bool reanchoring: false
  visible: window.present && !window.reanchoring""",
        ),
        (
            """  readonly property string position: dock ? dock.position : "bottom"
  readonly property bool vertical: dock ? dock.vertical : false""",
            """  readonly property string position: dock ? dock.position : "bottom"
  readonly property bool vertical: dock ? dock.vertical : false
  property string surfaceEdge: position
  readonly property bool surfaceVertical: surfaceEdge === "left" || surfaceEdge === "right\"""",
        ),
        (
            """  onPositionChanged: {
    if (!window.moveRequested) return
    window.moveRequested = false
    window.holdOpenBriefly()
  }""",
            """  // Flipping between horizontal and vertical edges switches which axis is
  // doubly anchored (size 0 in zwlr_layer_surface_v1). Unmapping across the
  // orientation change destroys the live layer surface so the new size and
  // anchors commit together before the render thread resumes.
  function syncSurfaceEdge() {
    var nextVertical = window.position === "left" || window.position === "right"
    var remapping = window.surfaceVertical !== nextVertical && window.visible
    if (remapping) window.reanchoring = true
    window.surfaceEdge = window.position
    if (remapping) window.reanchoring = false
  }

  onPositionChanged: {
    if (window.visible) window.syncSurfaceEdge()
    if (!window.moveRequested) return
    window.moveRequested = false
    window.holdOpenBriefly()
  }

  onVisibleChanged: {
    if (window.reanchoring) return
    if (window.visible) window.syncSurfaceEdge()
    else window.surfaceEdge = Qt.binding(function() { return window.position })
  }""",
        ),
        (
            "  Component.onCompleted: if (dock) dock.readMode(workspaceId)",
            """  Component.onCompleted: {
    if (window.visible) window.surfaceEdge = window.position
    if (dock) dock.readMode(workspaceId)
  }""",
        ),
        (
            """  anchors {
    top: window.position !== "bottom"
    bottom: window.position !== "top"
    left: window.position !== "right"
    right: window.position !== "left"
  }

  implicitWidth: window.vertical ? window.gap + window.slotSize + window.popupRoom + window.submenuRoom : 0
  implicitHeight: window.vertical ? 0 : window.gap + window.slotSize + window.popupRoom""",
            """  anchors {
    top: window.surfaceEdge !== "bottom"
    bottom: window.surfaceEdge !== "top"
    left: window.surfaceEdge !== "right"
    right: window.surfaceEdge !== "left"
  }

  implicitWidth: window.surfaceVertical ? window.gap + window.slotSize + window.popupRoom + window.submenuRoom : 0
  implicitHeight: window.surfaceVertical ? 0 : window.gap + window.slotSize + window.popupRoom""",
        ),
        (
            """  HyprlandFocusGrab {
    active: window.menuOpen
    windows: [window]
    onCleared: window.closeMenu()
  }""",
            """  HyprlandFocusGrab {
    active: window.menuOpen && window.visible
    windows: [window]
    onCleared: if (!window.reanchoring) window.closeMenu()
  }""",
        ),
    ],
    "function syncSurfaceEdge()",
)
