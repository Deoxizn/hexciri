import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/dock/DockWindow.qml"

# hunk 1 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // One screen's dock. Mapped only while this screen is on a workspace that has
OLD_0 = r"""import qs.Ui
import "DockModel.js" as DockModel

// One screen's dock. Mapped only while this screen is on a floating workspace
// so tiled workspaces do not hold a live layer surface and dmabuf swapchain.
PanelWindow {
  id: window
  visible: window.shown
  // Right-to-left languages read this window mirrored.
  Binding { target: window.contentItem; property: "LayoutMirroring.enabled"; value: Commons.I18n.rightToLeft }
  Binding { target: window.contentItem; property: "LayoutMirroring.childrenInherit"; value: true }
"""

NEW_0 = r"""import qs.Ui
import "DockModel.js" as DockModel

// One screen's dock. Mapped only while this screen is on a workspace that has
// one, so a session with the tiled dock turned off holds no live layer surface
// and dmabuf swapchain on its tiled workspaces. Under a fullscreen window it
// stays mapped and as it was, since the compositor keeps it out of sight:
// mapping it again would bring the dock in several frames late on the way
// back to a workspace that shows it.
PanelWindow {
  id: window
  visible: window.present
  // Right-to-left languages read this window mirrored.
  Binding { target: window.contentItem; property: "LayoutMirroring.enabled"; value: Commons.I18n.rightToLeft }
  Binding { target: window.contentItem; property: "LayoutMirroring.childrenInherit"; value: true }
"""

# hunk 2 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): readonly property int workspaceId: workspace ? workspace.id : -1
OLD_1 = r"""  readonly property int workspaceId: workspace ? workspace.id : -1
  // The most fullscreen window on the workspace, as Hyprland counts it: 1 is
  // maximized, and 2 or 3 fullscreen.
  readonly property int fullscreenMode: {
    var mode = 0
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
"""

NEW_1 = r"""  readonly property int workspaceId: workspace ? workspace.id : -1
  // The most fullscreen window on the workspace, as Hyprland counts it: 1 is
  // maximized, and 2 or 3 fullscreen.
  readonly property int fullscreenMode: currentFullscreenMode()

  function currentFullscreenMode() {
    var mode = 0
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
"""

# hunk 3 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_2 = r"""    }
    return mode
  }
  readonly property bool shown: !!dock && dock.isFloating(workspaceId) && fullscreenMode < 2
  // With auto-hide on, the dock waits off screen until the pointer reaches its
  // edge, and stays while the pointer, a menu, or a drag still needs it. A
  // maximized window hides the dock the same way, so it can still be called up.
  readonly property bool autohide: !!dock && (dock.autohide || fullscreenMode === 1)
  property bool revealed: false
  readonly property bool menuOpen: menuItem !== null || settingsMenu
  readonly property bool tucked: autohide && !(revealed || menuOpen || dragging || insertIndex >= 0)
  readonly property bool contentShown: shown && !tucked

  readonly property int gap: Style.spacing.xs
"""

NEW_2 = r"""    }
    return mode
  }

  // Whether a fullscreen window is over the dock, worked out afresh: asked in
  // the middle of a switch of workspace, the properties above may not have
  // caught up with it yet.
  function covered() {
    return currentFullscreenMode() >= 2
  }
  readonly property bool floating: !!dock && dock.isFloating(workspaceId)
  // Whether the workspace has a window on it. One minimized to the dock waits
  // on a workspace of its own, so it does not count.
  readonly property bool occupied: {
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      if (toplevels[i].workspace && toplevels[i].workspace.id === workspaceId) return true
    }
    return false
  }
  // An auto dock is glassy once its workspace has a window, and clear on
  // the wallpaper of an empty one.
  readonly property bool glassy: !!dock && (dock.background === "glassy" || (dock.background === "auto" && occupied))
  readonly property bool present: !!dock && dock.visibility !== "off" && (floating || !!workspace)
  readonly property bool shown: present && fullscreenMode < 2
  // A hidden dock waits off screen until the pointer reaches its edge, and
  // stays while the pointer, a menu, or a drag still needs it. As it comes, the
  // dock stays out on an empty workspace, where it is the way to start
  // something, and hides once the workspace has a window. It can also be set to
  // stay out always or to hide always. A maximized window hides it either way,
  // so it can still be called up.
  readonly property bool autohide: !!dock && (dock.visibility === "hidden" || fullscreenMode === 1 || (dock.visibility === "first-app" && occupied))
  property bool revealed: false
  readonly property bool menuOpen: menuItem !== null || settingsMenu
  readonly property bool tucked: autohide && !(revealed || menuOpen || dragging || movingDock || holdOpen || insertIndex >= 0)
  readonly property bool contentShown: shown && !tucked

  readonly property int gap: Style.spacing.xs
"""

# hunk 4 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): readonly property int gap: Style.spacing.xs
OLD_3 = r"""
  readonly property int gap: Style.spacing.xs
  readonly property int iconSize: Math.round(36 * Style.fontScale)
  // Each app has a square slot with its icon in the middle, and the slots run
  // straight to the edge of the dock.
  readonly property int iconInset: Style.spacing.md
  readonly property int slotSize: iconSize + iconInset * 2
  // An app that is starting pulses down to this.
  readonly property real pulseOpacity: 0.7
  // Room inward of the dock for its menus: the tallest, the apps button's,
"""

NEW_3 = r"""
  readonly property int gap: Style.spacing.xs
  readonly property int iconSize: Math.round(36 * Style.fontScale)
  // Each slot includes the gap at the screen edge. These offsets keep the
  // icons and shelf inset when the extra space comes before them.
  readonly property int iconInset: Style.spacing.md
  readonly property int slotSize: iconSize + iconInset * 2
  readonly property int leftInset: position === "left" ? gap : 0
  readonly property int topInset: position === "top" ? gap : 0
  // An app that is starting pulses down to this.
  readonly property real pulseOpacity: 0.7
  // Room inward of the dock for its menus: the tallest, the apps button's,
"""

# hunk 5 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // Room inward of the dock for its menus: the tallest, the apps button's,
OLD_4 = r"""  // Room inward of the dock for its menus: the tallest, the apps button's,
  // has five rows.
  readonly property int popupRoom: Style.spacing.popupRowHeight * 5 + Style.spacing.sm * 2 + Style.normalBorderWidth * 2 + gap * 2
  // Icons pop away from the screen edge.
  readonly property int popOrigin: position === "top" ? Item.Top
    : position === "left" ? Item.Left
"""

NEW_4 = r"""  // Room inward of the dock for its menus: the tallest, the apps button's,
  // has five rows.
  readonly property int popupRoom: Style.spacing.popupRowHeight * 5 + Style.spacing.sm * 2 + Style.normalBorderWidth * 2 + gap * 2
  // A submenu opens beside the menu, which a vertical dock needs the width for.
  // It is as wide as the widest choice any of the submenus holds, so none is
  // clipped by the window, and the window does not resize as one opens.
  readonly property int submenuRoom: Math.max(Style.space(140), Math.ceil(submenu.widestOf(false))) + Style.spacing.sm * 2 + Style.normalBorderWidth * 2 + gap
  // Icons pop away from the screen edge.
  readonly property int popOrigin: position === "top" ? Item.Top
    : position === "left" ? Item.Left
"""

# hunk 6 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): property point dropPoint
OLD_5 = r"""  property point dropPoint
  // Where an app dragged in from the app grid would land, or -1.
  property int insertIndex: -1

  // Where this window sits on its screen, which a point from the app grid's
  // fullscreen surface is given in: against its edge, clear of the space
"""

NEW_5 = r"""  property point dropPoint
  // Where an app dragged in from the app grid would land, or -1.
  property int insertIndex: -1
  // The apps button dragged toward another screen edge moves the dock there,
  // to any edge but the bar's.
  property bool movingDock: false
  // A dock that has just moved stays out a moment, auto-hide or not, so it is
  // seen to have arrived rather than vanishing as it lands.
  property bool holdOpen: false

  function holdOpenBriefly() {
    window.holdOpen = true
    holdTimer.restart()
  }

  // A move asked for here: by the drag or the Position menu. The saved
  // position lands a moment later, so the dock is held open from the request
  // and again from its arrival. A position that arrives unasked, as the saved
  // one does at startup, holds nothing open.
  property bool moveRequested: false

  function moveTo(edge) {
    window.moveRequested = true
    window.holdOpenBriefly()
    Util.execDetached("hexciri-dock position " + edge)
  }

  onPositionChanged: {
    if (!window.moveRequested) return
    window.moveRequested = false
    window.holdOpenBriefly()
  }

  Timer {
    id: holdTimer
    interval: 1000
    onTriggered: {
      window.holdOpen = false
      if (window.autohide) hideTimer.restart()
    }
  }

  // The edge the pointer is nearest while the dock is dragged, shown by the
  // outline that previews the move.
  function trackMove(point) {
    if (!window.dock) return
    window.dock.moveScreen = window.screen
    window.dock.moveLength = window.vertical ? body.height : body.width
    window.dock.moveThickness = window.slotSize
    window.dock.moveEdge = DockModel.nearestEdge(point.x, point.y, window.screen.width, window.screen.height, window.barEdge)
  }

  function endMove() {
    window.movingDock = false
    if (!window.dock) return
    window.dock.moveEdge = ""
    window.dock.moveScreen = null
  }
  // The bar's edge, which the dock keeps off. A hidden bar holds none.
  readonly property string barEdge: dock && dock.shell && dock.shell.bar && !dock.shell.bar.barHidden ? String(dock.shell.bar.position || "top") : ""

  // Where this window sits on its screen, which a point from the app grid's
  // fullscreen surface is given in: against its edge, clear of the space
"""

# hunk 7 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): if (window.autohide) hideTimer.restart()
OLD_6 = r"""    if (window.autohide) hideTimer.restart()
  }

  // The slot a point along the dock falls before, counting from the first app.
  function slotIndexAt(point) {
    var along = window.vertical ? point.y : point.x
    var first = window.slotSize
"""

NEW_6 = r"""    if (window.autohide) hideTimer.restart()
  }

  // The slot a point along the dock falls before, counting from the first app,
  // which comes after the apps button.
  function slotIndexAt(point) {
    var along = window.vertical ? point.y : point.x
    var first = window.slotSize
"""

# hunk 8 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_7 = r"""  }
  property var menuItem: null
  property Item menuSlot: null
  // The apps button's menu: where the dock sits and whether it hides.
  property bool settingsMenu: false

  onWorkspaceIdChanged: if (dock) dock.readMode(workspaceId)
  onShownChanged: {
"""

NEW_7 = r"""  }
  property var menuItem: null
  property Item menuSlot: null
  // The apps button's menu: where the dock sits, the layout, and when the dock
  // is out. Each opens its choices in a submenu beside it, on hover as a menu
  // bar's do, or on a click.
  property bool settingsMenu: false
  property string openSubmenu: ""
  // Whether the submenu opens on the near side of the menu, for the rows'
  // marks to point that way.
  readonly property bool submenuBefore: submenu.x < menu.x

  onWorkspaceIdChanged: if (dock) dock.readMode(workspaceId)
  onShownChanged: {
"""

# hunk 9 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): onShownChanged: {
OLD_8 = r"""  onShownChanged: {
    if (shown) return
    closeMenu()
    window.revealed = false
  }
  Component.onCompleted: if (dock) dock.readMode(workspaceId)
"""

NEW_8 = r"""  onShownChanged: {
    if (shown) return
    closeMenu()
    endMove()
    window.revealed = false
  }
  Component.onCompleted: if (dock) dock.readMode(workspaceId)
"""

# hunk 10 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): function openSettingsMenu(slot) {
OLD_9 = r"""
  function openSettingsMenu(slot) {
    window.menuItem = null
    window.settingsMenu = true
    window.menuSlot = slot
  }

  function settleShifts() {
"""

NEW_9 = r"""
  function openSettingsMenu(slot) {
    window.menuItem = null
    window.openSubmenu = ""
    window.settingsMenu = true
    window.menuSlot = slot
  }

  // The layout picked here goes to the workspace the dock is on and becomes
  // the default every workspace uses, as under Appearance > Workspace Layout.
  // Other workspaces with windows on them keep the layout they have. The
  // layout commands act on the focused workspace, so a choice on another
  // screen's dock focuses that screen first. The default is saved only when
  // it changes, as saving it reloads Hyprland, and not at all for a workspace
  // that cannot take a layout, such as a named one.
  function setLayout(mode) {
    var command = "hexciri-hyprland-workspace-layout-toggle " + mode
      + " && if [[ $(hexciri-hyprland-workspace-layout-default) != \"" + mode + "\" ]]; then hexciri-hyprland-workspace-layout-default " + mode + "; fi"
    if (window.monitor && !window.monitor.focused)
      command = "hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ monitor = \"" + window.monitor.name + "\" })") + " >/dev/null && { " + command + "; }"
    Util.execDetached(command)
  }

  function settleShifts() {
"""

# hunk 11 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): function closeMenu() {
OLD_10 = r"""  function closeMenu() {
    window.menuItem = null
    window.settingsMenu = false
    window.menuSlot = null
    if (window.autohide) hideTimer.restart()
  }
"""

NEW_10 = r"""  function closeMenu() {
    window.menuItem = null
    window.settingsMenu = false
    window.openSubmenu = ""
    window.menuSlot = null
    if (window.autohide) hideTimer.restart()
  }
"""

# hunk 12 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): if (window.position === "left") return body.x + body.width + window.gap
OLD_11 = r"""    if (window.position === "left") return body.x + body.width + window.gap
    if (window.position === "right") return body.x - window.gap - popup.width
    return Math.max(window.gap, Math.min(window.width - popup.width - window.gap, center - popup.width / 2))
  }

  function popupY(slot, popup) {
"""

NEW_11 = r"""    if (window.position === "left") return body.x + body.width + window.gap
    if (window.position === "right") return body.x - window.gap - popup.width
    return Math.max(window.gap, Math.min(window.width - popup.width - window.gap, center - popup.width / 2))
  }

  // A submenu sits beside the menu, away from the dock, with its first row
  // level with the row that opened it, as far as the room inward of the dock
  // allows. It overlaps the menu by a border, as macOS's do, so the two share
  // one edge rather than standing a sliver apart.
  function submenuX(popup) {
    var after = menu.x + menu.width - Style.normalBorderWidth
    var before = menu.x - popup.width + Style.normalBorderWidth
    if (window.position === "left") return after
    if (window.position === "right") return before
    if (Commons.I18n.rightToLeft) return before >= window.gap ? before : after
    return after + popup.width <= window.width - window.gap ? after : before
  }

  function submenuY(row, popup) {
    if (!row) return 0
    var top = menu.y + menuColumn.y + row.y - popup.contentTopInset
    var low = window.position === "top" ? body.y + body.height + window.gap : window.gap
    var high = window.position === "bottom" ? body.y - window.gap - popup.height : window.height - popup.height - window.gap
    return Math.max(low, Math.min(high, top))
  }

  function popupY(slot, popup) {
"""

# hunk 13 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): right: window.position !== "left"
OLD_12 = r"""    right: window.position !== "left"
  }

  implicitWidth: window.vertical ? window.gap + window.slotSize + window.popupRoom : 0
  implicitHeight: window.vertical ? 0 : window.gap + window.slotSize + window.popupRoom

  mask: Region {
"""

NEW_12 = r"""    right: window.position !== "left"
  }

  implicitWidth: window.vertical ? window.gap + window.slotSize + window.popupRoom + window.submenuRoom : 0
  implicitHeight: window.vertical ? 0 : window.gap + window.slotSize + window.popupRoom

  mask: Region {
"""

# hunk 14 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): Region { item: window.shown && window.autohide ? edgeTrigger : null }
OLD_13 = r"""
    Region { item: window.shown && window.autohide ? edgeTrigger : null }
    Region { item: menu.visible ? menu : null }
  }

  onAutohideChanged: window.revealed = false
"""

NEW_13 = r"""
    Region { item: window.shown && window.autohide ? edgeTrigger : null }
    Region { item: menu.visible ? menu : null }
    Region { item: submenu.visible ? submenu : null }
  }

  onAutohideChanged: window.revealed = false
"""

# hunk 15 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // Long enough to cross a gap between the edge and the icons, no longer.
OLD_14 = r"""    // Long enough to cross a gap between the edge and the icons, no longer.
    interval: 150
    onTriggered: {
      if (!bodyHover.hovered && !edgeHover.hovered && !window.menuOpen && !window.dragging) window.revealed = false
    }
  }
"""

NEW_14 = r"""    // Long enough to cross a gap between the edge and the icons, no longer.
    interval: 150
    onTriggered: {
      if (!bodyHover.hovered && !edgeHover.hovered && !window.menuOpen && !window.dragging && !window.movingDock && !window.holdOpen) window.revealed = false
    }
  }
"""

# hunk 16 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_15 = r"""    }
  }

  // The strip along the screen edge that brings an auto-hidden dock back.
  Item {
    id: edgeTrigger
"""

NEW_15 = r"""    }
  }

  // The zone that brings an auto-hidden dock back and keeps it out. Tucked, it
  // is a strip along the screen edge, running past both ends of the dock so a
  // pointer aimed at the last icon still lands in it. Out, it reaches around
  // the dock by half its depth, so a pointer straying just off the icons does
  // not send the dock away.
  Item {
    id: edgeTrigger
"""

# hunk 17 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): Item {
OLD_16 = r"""  Item {
    id: edgeTrigger

    readonly property int depth: window.gap + Style.spacing.xxs

    x: window.position === "left" ? 0 : window.position === "right" ? window.width - depth : body.x
    y: window.position === "top" ? 0 : window.position === "bottom" ? window.height - depth : body.y
    width: window.vertical ? depth : body.width
    height: window.vertical ? body.height : depth

    HoverHandler {
      id: edgeHover
"""

NEW_16 = r"""  Item {
    id: edgeTrigger

    readonly property int margin: Math.round((window.slotSize + window.gap) / 2)
    readonly property int depth: window.tucked ? (window.gap + Style.spacing.xxs) * 2 : window.gap + window.slotSize + margin
    readonly property int length: (window.vertical ? body.height : body.width) + margin * 2

    x: window.position === "left" ? 0 : window.position === "right" ? window.width - depth : body.x - margin
    y: window.position === "top" ? 0 : window.position === "bottom" ? window.height - depth : body.y - margin
    width: window.vertical ? depth : length
    height: window.vertical ? length : depth

    HoverHandler {
      id: edgeHover
"""

# hunk 18 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): onCleared: window.closeMenu()
OLD_17 = r"""    onCleared: window.closeMenu()
  }

  Item {
    id: body

    // The strip keeps its order in every language, like the bar: drags and
    // drops reckon slots along x from the first app. Only the menu mirrors.
"""

NEW_17 = r"""    onCleared: window.closeMenu()
  }

  // A glassy dock stands its icons on a see-through shelf of the theme's
  // background, which Hyprland blurs behind (the dock-glassy toggle, as for a
  // glassy bar); a clear one leaves them bare on whatever is under them. An
  // auto dock goes by its workspace having a window and not by what the
  // dock is over: any choice made by that was wrong on some window.
  //
  // The shelf belongs to the dock, and slides and dims with it. It wraps the
  // icons and not the slots the icons sit in, so it is slim and stands clear
  // of the screen edge, with more room past the ends than across: equal
  // room looks tighter at the ends, where the icons' own shapes fall away.
  // Along a side it is as wide as the slots: icons are as wide as they get
  // more often than as tall, and a slim shelf pinches them.
  Rectangle {
    readonly property int inset: window.iconInset - Style.spacing.sm
    readonly property int past: Style.spacing.xxs

    id: shelf

    // The window that makes an auto dock glassy can also send the dock
    // off, and the shelf would flash onto it as it left. A dock on its way out
    // stays as it was, and has the shelf the next time it comes. Asked once
    // everything the window changes has settled, in whichever order the
    // bindings update.
    property bool on: false
    readonly property bool leaving: window.tucked && body.tuck < body.tuckTarget

    function place() {
      if (!(window.glassy && leaving)) on = window.glassy
    }

    onLeavingChanged: place()
    Component.onCompleted: place()

    Connections {
      target: window
      function onGlassyChanged() { Qt.callLater(shelf.place) }
    }

    visible: on && window.present && body.tuck < window.slotSize + window.gap
    opacity: body.opacity
    color: Util.alpha(Commons.Color.background, 0.35)
    radius: Math.round(window.slotSize * 0.2)
    x: window.vertical ? body.x + window.leftInset : body.x - past
    y: window.vertical ? body.y - past : body.y + window.topInset + inset
    width: window.vertical ? window.slotSize : body.width + past * 2
    height: window.vertical ? body.height + past * 2 : window.slotSize - inset * 2
  }

  Item {
    id: body

    // Dimmed while the dock is being dragged to another edge.
    opacity: window.movingDock ? 0.45 : 1
    Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    // The strip keeps its order in every language, like the bar: drags and
    // drops reckon slots along x from the first app. Only the menu mirrors.
"""

# hunk 19 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): width: slots.implicitWidth
OLD_18 = r"""    width: slots.implicitWidth
    height: slots.implicitHeight
    // How far the dock is tucked past its edge. Auto-hide slides it, but only
    // while the dock is on screen: arriving on a floating workspace shows it
    // where it belongs at once.
    property real tuck: window.tucked ? window.slotSize + window.gap : 0

    // Tucking away is quicker than coming back. A gentler curve than
    // Style.easeOut, which crosses the short slide in a frame or two.
    Behavior on tuck {
      id: tuckMotion
      enabled: window.shown
      NumberAnimation {
        duration: Style.duration(tuckMotion.targetValue > 0 ? 120 : 180)
        easing.type: Easing.OutCubic
      }
    }
"""

NEW_18 = r"""    width: slots.implicitWidth
    height: slots.implicitHeight
    // How far the dock is tucked past its edge. Auto-hide slides it, but only
    // on the workspace it was already out on: a dock that was not shown, or
    // one arriving with a switch of workspace, is where it belongs at once.
    // Switching happens all day, and a dock sliding off as the windows come
    // in says nothing about where either went.
    readonly property real tuckTarget: window.tucked ? window.slotSize + window.gap : 0
    property real tuck: 0
    // The workspace the dock has been placed on. It follows a switch only
    // once everything the switch changes has settled, so whatever comes of
    // the switch finds the two apart, in whichever order the bindings update.
    property int tuckWorkspace: -1

    // Under a fullscreen window the dock is out of sight and stays where it
    // was on the workspace before. The compositor brings a layer it hid back
    // as last drawn, some frames before the shell can draw it again, and the
    // workspace gone back to is most often the one just left: tucked here, the
    // wallpaper would stand without its dock for those frames.
    function placeTuck() {
      if (window.covered()) return
      tuckMotion.stop()
      if (window.present && tuckWorkspace === window.workspaceId) {
        tuckMotion.to = tuckTarget
        tuckMotion.start()
      } else {
        tuck = tuckTarget
      }
    }
"""

# hunk 20 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_19 = r"""      }
    }

    x: window.position === "left" ? window.gap - tuck
      : window.position === "right" ? window.width - width - window.gap + tuck
      : Math.round((window.width - width) / 2)
    y: window.position === "top" ? window.gap - tuck
      : window.position === "bottom" ? window.height - height - window.gap + tuck
      : Math.round((window.height - height) / 2)

    HoverHandler {
"""

NEW_19 = r"""      }
    }

    function catchUpTuck() {
      if (window.covered()) return
      tuckMotion.stop()
      tuck = tuckTarget
    }

    function settleWorkspace() {
      tuckWorkspace = window.workspaceId
    }

    onTuckTargetChanged: placeTuck()
    Component.onCompleted: {
      settleWorkspace()
      tuck = tuckTarget
    }

    Connections {
      target: window
      function onWorkspaceIdChanged() { Qt.callLater(body.settleWorkspace) }
      function onShownChanged() { body.catchUpTuck() }
    }

    // Tucking away is quicker than coming back, though not so quick that the
    // dock seems to vanish rather than slide off. A gentler curve than
    // Style.easeOut, which crosses the short slide in a frame or two.
    NumberAnimation {
      id: tuckMotion
      target: body
      property: "tuck"
      duration: Style.duration(tuckMotion.to > 0 ? 156 : 180)
      easing.type: Easing.OutCubic
    }

    x: window.position === "left" ? -tuck
      : window.position === "right" ? window.width - width + tuck
      : Math.round((window.width - width) / 2)
    y: window.position === "top" ? -tuck
      : window.position === "bottom" ? window.height - height + tuck
      : Math.round((window.height - height) / 2)

    HoverHandler {
"""

# hunk 21 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): property bool pressed: mouse.pressed
OLD_20 = r"""    property bool pressed: mouse.pressed
    property alias mouse: mouse

    width: window.slotSize
    height: window.slotSize

    MouseArea {
      id: mouse
"""

NEW_20 = r"""    property bool pressed: mouse.pressed
    property alias mouse: mouse

    width: window.slotSize + (window.vertical ? window.gap : 0)
    height: window.slotSize + (window.vertical ? 0 : window.gap)

    MouseArea {
      id: mouse
"""

# hunk 22 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): id: appsSlot
OLD_21 = r"""    id: appsSlot

    property real displayedShift: window.insertIndex >= 0 ? -window.slotSize / 2 : 0

    Behavior on displayedShift {
      enabled: window.animateShifts
"""

NEW_21 = r"""    id: appsSlot

    property real displayedShift: window.insertIndex >= 0 ? -window.slotSize / 2 : 0
    property point pressPoint
    property bool dragged: false

    mouse.cursorShape: window.movingDock ? Qt.ClosedHandCursor : Qt.PointingHandCursor

    // Where the pointer is on the screen, which the dock's edge is chosen by.
    function screenPoint(event) {
      var at = window.origin()
      var point = appsSlot.mapToItem(window.contentItem, event.x, event.y)
      return Qt.point(at.x + point.x, at.y + point.y)
    }

    // Only the left button drags; another pressed meanwhile is no part of it.
    // A drag dropped away from the button is followed by no click to clear
    // its mark, so any press outside a drag starts clean.
    mouse.onPressed: function(event) {
      if (!window.movingDock) appsSlot.dragged = false
      if (event.button === Qt.LeftButton) appsSlot.pressPoint = Qt.point(event.x, event.y)
    }

    // Past a short way from where it was pressed, the press is a move of the
    // whole dock rather than a click. From then on the dock dims and an
    // outline shows the edge it would land on.
    mouse.onPositionChanged: function(event) {
      if (!(appsSlot.mouse.pressedButtons & Qt.LeftButton)) return
      if (!window.movingDock) {
        if (Math.hypot(event.x - appsSlot.pressPoint.x, event.y - appsSlot.pressPoint.y) < Style.space(6)) return
        window.closeMenu()
        appsSlot.dragged = true
        window.movingDock = true
      }
      window.trackMove(appsSlot.screenPoint(event))
    }

    mouse.onReleased: function(event) {
      if (!window.movingDock || event.button !== Qt.LeftButton) return
      window.trackMove(appsSlot.screenPoint(event))
      var edge = window.dock ? window.dock.moveEdge : ""
      window.endMove()
      if (edge && edge !== window.position) window.moveTo(edge)
      else if (window.autohide) hideTimer.restart()
    }

    mouse.onCanceled: {
      window.endMove()
      if (window.autohide) hideTimer.restart()
    }

    Behavior on displayedShift {
      enabled: window.animateShifts
"""

# hunk 23 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_22 = r"""    }

    mouse.onClicked: function(event) {
      if (event.button === Qt.RightButton) {
        window.openSettingsMenu(appsSlot)
        return
"""

NEW_22 = r"""    }

    mouse.onClicked: function(event) {
      // A drag ends in a release over the button, which is not a click on it.
      if (appsSlot.dragged) {
        appsSlot.dragged = false
        return
      }
      if (event.button === Qt.RightButton) {
        window.openSettingsMenu(appsSlot)
        return
"""

# hunk 24 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // rather than taken from a font, so its edges stay crisp on the
OLD_23 = r"""    // rather than taken from a font, so its edges stay crisp on the
    // transparent dock and it fills its slot like the app icons beside it.
    Item {
      x: window.iconInset
      y: window.iconInset
      width: window.iconSize
      height: window.iconSize
      scale: appsSlot.hovered ? 1.15 : 1
"""

NEW_23 = r"""    // rather than taken from a font, so its edges stay crisp on the
    // transparent dock and it fills its slot like the app icons beside it.
    Item {
      x: window.leftInset + window.iconInset
      y: window.topInset + window.iconInset
      width: window.iconSize
      height: window.iconSize
      scale: appsSlot.hovered ? 1.15 : 1
"""

# hunk 25 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } 
OLD_24 = r"""      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

      Grid {
        readonly property int square: Math.round(window.iconSize * 0.22)
        // A theme change fades it with the bar's palette.
        property color tint: Commons.Color.bar.text
"""

NEW_24 = r"""      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

      Grid {
        // Snapped to device pixels, so a scaled display can use its half steps.
        readonly property real square: Math.round(window.iconSize * 0.185 * Screen.devicePixelRatio) / Screen.devicePixelRatio
        // A theme change fades it with the bar's palette.
        property color tint: Commons.Color.bar.text
"""

# hunk 26 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): anchors.centerIn: parent
OLD_25 = r"""
        anchors.centerIn: parent
        columns: 3
        spacing: Math.round(window.iconSize * 0.1)

        Repeater {
          model: 9
"""

NEW_25 = r"""
        anchors.centerIn: parent
        columns: 3
        spacing: Math.round(window.iconSize * 0.09)

        Repeater {
          model: 9
"""

# hunk 27 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // Apps are drawn in full, running or not, and one that is starting pulses.
OLD_26 = r"""
    // Apps are drawn in full, running or not, and one that is starting pulses.
    AppIcon {
      x: window.iconInset
      y: window.iconInset
      width: window.iconSize
      height: window.iconSize
      source: window.dock && appSlot.modelData ? window.dock.iconFor(appSlot.modelData) : ""
"""

NEW_26 = r"""
    // Apps are drawn in full, running or not, and one that is starting pulses.
    AppIcon {
      x: window.leftInset + window.iconInset
      y: window.topInset + window.iconInset
      width: window.iconSize
      height: window.iconSize
      source: window.dock && appSlot.modelData ? window.dock.iconFor(appSlot.modelData) : ""
"""

# hunk 28 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): y: menu.contentTopInset
OLD_27 = r"""      y: menu.contentTopInset
      width: menu.width - menu.contentLeftInset - menu.contentRightInset

      Repeater {
        model: [["top", Commons.I18n.t("dock.positionTop")], ["bottom", Commons.I18n.t("dock.positionBottom")], ["left", Commons.I18n.t("dock.positionLeft")], ["right", Commons.I18n.t("dock.positionRight")]]

        // Each row acts, then closes the menu: the actions read its item.
        delegate: PopupMenuRow {
          required property var modelData

          visible: window.settingsMenu
          text: modelData[1]
          checked: window.position === modelData[0]
          onTriggered: {
            Util.execDetached("hexciri-dock position " + modelData[0])
            window.closeMenu()
          }
        }
      }

      PopupMenuRow {
"""

NEW_27 = r"""      y: menu.contentTopInset
      width: menu.width - menu.contentLeftInset - menu.contentRightInset

      PopupMenuRow {
        id: positionRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.position")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "position"
        onHoveredChanged: if (hovered) window.openSubmenu = "position"
        onTriggered: window.openSubmenu = "position"
      }

      PopupMenuRow {
"""

# hunk 29 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_28 = r"""      }

      PopupMenuRow {
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.autoHide")
        checked: window.autohide
        onTriggered: {
          Util.execDetached("hexciri-dock autohide " + (window.autohide ? "off" : "on"))
          window.closeMenu()
        }
      }

      PopupMenuRow {
"""

NEW_28 = r"""      }

      PopupMenuRow {
        id: layoutRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.layout")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "layout"
        onHoveredChanged: if (hovered) window.openSubmenu = "layout"
        onTriggered: window.openSubmenu = "layout"
      }

      PopupMenuRow {
        id: visibilityRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.visibility")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "visibility"
        onHoveredChanged: if (hovered) window.openSubmenu = "visibility"
        onTriggered: window.openSubmenu = "visibility"
      }

      PopupMenuRow {
        id: backgroundRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.background")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "background"
        onHoveredChanged: if (hovered) window.openSubmenu = "background"
        onTriggered: window.openSubmenu = "background"
      }

      PopupMenuRow {
"""

# hunk 30 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): BorderSurface {
OLD_29 = r"""      }
    }
  }
}
"""

NEW_29 = '      }\n    }\n  }\n\n  BorderSurface {\n    id: submenu\n\n    // Wide enough for its longest choice with its tick, which a translation\n    // can make longer than any in English: of the choices showing, or of every\n    // submenu\'s.\n    function widestOf(showing) {\n      var width = 0\n      for (var i = 0; i < submenuColumn.children.length; i++) {\n        var choice = submenuColumn.children[i]\n        if ((choice.visible || !showing) && choice.contentWidth > width) width = choice.contentWidth\n      }\n      return width\n    }\n    readonly property Item row: window.openSubmenu === "position" ? positionRow\n      : window.openSubmenu === "layout" ? layoutRow\n      : window.openSubmenu === "visibility" ? visibilityRow\n      : window.openSubmenu === "background" ? backgroundRow\n      : null\n\n    visible: menu.visible && window.settingsMenu && !!row\n    width: Math.max(Style.space(140), Math.ceil(widestOf(true))) + padding * 2\n    height: submenuColumn.implicitHeight + padding * 2\n    x: window.submenuX(submenu)\n    y: window.submenuY(row, submenu)\n    radius: Style.cornerRadius\n    color: Commons.Color.popups.background\n    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)\n    padding: Style.spacing.sm\n\n    Column {\n      id: submenuColumn\n      x: submenu.contentLeftInset\n      y: submenu.contentTopInset\n      width: submenu.width - submenu.contentLeftInset - submenu.contentRightInset\n\n      Repeater {\n        model: [["top", Commons.I18n.t("dock.positionTop")], ["bottom", Commons.I18n.t("dock.positionBottom")], ["left", Commons.I18n.t("dock.positionLeft")], ["right", Commons.I18n.t("dock.positionRight")]]\n\n        // Each row acts, then closes the menu: the actions read its item.\n        delegate: PopupMenuRow {\n          required property var modelData\n\n          // The bar\'s edge is no place for the dock, so it isn\'t offered.\n          visible: window.openSubmenu === "position" && modelData[0] !== window.barEdge\n          text: modelData[1]\n          checked: window.position === modelData[0]\n          onTriggered: {\n            if (modelData[0] !== window.position) window.moveTo(modelData[0])\n            window.closeMenu()\n          }\n        }\n      }\n\n      Repeater {\n        model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["floating", Commons.I18n.t("dock.layoutFloating")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")]]\n\n        delegate: PopupMenuRow {\n          required property var modelData\n\n          visible: window.openSubmenu === "layout"\n          text: modelData[1]\n          // The layout of the workspace being looked at, which picking one\n          // switches along with the default.\n          checked: !!window.dock && (window.dock.modes[window.workspaceId] || "dwindle") === modelData[0]\n          onTriggered: {\n            window.setLayout(modelData[0])\n            window.closeMenu()\n          }\n        }\n      }\n\n      Repeater {\n        model: [["always", Commons.I18n.t("dock.visibilityAlways")], ["first-app", Commons.I18n.t("dock.visibilityFirstApp")], ["hidden", Commons.I18n.t("dock.visibilityHidden")]]\n\n        delegate: PopupMenuRow {\n          required property var modelData\n\n          visible: window.openSubmenu === "visibility"\n          text: modelData[1]\n          checked: !!window.dock && window.dock.visibility === modelData[0]\n          onTriggered: {\n            Util.execDetached("hexciri-dock visibility " + modelData[0])\n            window.closeMenu()\n          }\n        }\n      }\n\n      Repeater {\n        model: [["auto", Commons.I18n.t("dock.backgroundAuto")], ["glassy", Commons.I18n.t("dock.backgroundGlassy")], ["none", Commons.I18n.t("dock.backgroundClear")]]\n\n        delegate: PopupMenuRow {\n          required property var modelData\n\n          visible: window.openSubmenu === "background"\n          text: modelData[1]\n          checked: !!window.dock && window.dock.background === modelData[0]\n          onTriggered: {\n            Util.execDetached("hexciri-dock background " + modelData[0])\n            window.closeMenu()\n          }\n        }\n      }\n    }\n  }\n}\n'


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9), (OLD_10, NEW_10), (OLD_11, NEW_11), (OLD_12, NEW_12), (OLD_13, NEW_13), (OLD_14, NEW_14), (OLD_15, NEW_15), (OLD_16, NEW_16), (OLD_17, NEW_17), (OLD_18, NEW_18), (OLD_19, NEW_19), (OLD_20, NEW_20), (OLD_21, NEW_21), (OLD_22, NEW_22), (OLD_23, NEW_23), (OLD_24, NEW_24), (OLD_25, NEW_25), (OLD_26, NEW_26), (OLD_27, NEW_27), (OLD_28, NEW_28), (OLD_29, NEW_29)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '  visible: window.present'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '    id: shelf'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '    function placeTuck() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: DockWindow.qml auto shelf + submenus + move + tuck")
else:
    print("shell/plugins/dock/DockWindow.qml already present, skipping")
