#!/usr/bin/env python3
"""Unit 57-123 block43: dock folder slots, menus and popover (coastalnotes' dock folders plugin, MIT)."""
import sys
from pathlib import Path

root = Path(sys.argv[1])
fp = root / "shell/plugins/dock/DockWindow.qml"
s = fp.read_text(encoding="utf-8")


def replace(old, new, label):
    global s
    if new in s:
        print(f"{label}: already present, skipping")
        return
    if s.count(old) != 1:
        raise SystemExit(f"DockWindow.qml: anchor {label} count {s.count(old)}, want 1")
    s = s.replace(old, new, 1)
    print(f"patched: {label}")


# Folder state and organization.
replace("  onWorkspaceIdChanged: if (dock) dock.readMode(workspaceId)\n",
        '  // Folder UI ported from coastalnotes dock folders plugin (MIT).\n  // Full license text: FOLDERS-LICENSE beside the dock files.\n  // Active folder popover state (hover-opened or click-pinned).\n  property string activeFolderKey: ""\n  property string activeFolderMode: "hover"\n  property rect activeFolderRect: Qt.rect(0, 0, 0, 0)\n  property string pendingHoverFolderKey: ""\n  property rect pendingHoverFolderRect: Qt.rect(0, 0, 0, 0)\n  property bool activeFolderSlotHovered: false\n  property bool folderPopoverHovered: false\n\n  function slotRectInBody(slot) {\n    if (!slot) return Qt.rect(0, 0, window.slotSize, window.slotSize)\n    var pt = slot.mapToItem(body, 0, 0)\n    return Qt.rect(pt.x, pt.y, slot.width, slot.height)\n  }\n\n  function findSlotForKey(key) {\n    for (var i = 0; i < appRepeater.count; i++) {\n      var slot = appRepeater.itemAt(i)\n      if (slot && slot.key === key) return slot\n    }\n    return null\n  }\n\n  function openFolder(key, slot, mode) {\n    if (!key || !window.dock || !window.dock.folderForKey(key)) return\n    folderCloseTimer.stop()\n    folderHoverOpenTimer.stop()\n    window.closeMenu()\n    window.activeFolderRect = window.slotRectInBody(slot || window.findSlotForKey(key))\n    window.activeFolderMode = mode || "hover"\n    window.activeFolderKey = key\n    if (window.autohide) window.revealed = true\n  }\n\n  function openFolderByKey(key, pinned) {\n    window.openFolder(key, window.findSlotForKey(key), pinned ? "click" : "hover")\n  }\n\n  function toggleFolderByKey(key) {\n    if (window.activeFolderKey === key && window.activeFolderMode === "click") window.closeFolder()\n    else window.openFolderByKey(key, true)\n  }\n\n  function closeFolder() {\n    folderHoverOpenTimer.stop()\n    folderCloseTimer.stop()\n    window.pendingHoverFolderKey = ""\n    window.activeFolderKey = ""\n    window.activeFolderMode = "hover"\n    if (window.autohide) hideTimer.restart()\n  }\n\n  function folderSlotHoverEntered(key, slot) {\n    folderCloseTimer.stop()\n    window.activeFolderSlotHovered = true\n    if (window.dragging || window.menuOpen) return\n    // If a folder is already open in click mode, leave it alone until dismissed.\n    if (window.activeFolderKey && window.activeFolderMode === "click") return\n    // If already open for this folder, keep it open.\n    if (window.activeFolderKey === key) return\n    window.pendingHoverFolderKey = key\n    window.pendingHoverFolderRect = window.slotRectInBody(slot)\n    folderHoverOpenTimer.restart()\n  }\n\n  function folderSlotHoverExited(key) {\n    if (window.pendingHoverFolderKey === key) {\n      folderHoverOpenTimer.stop()\n      window.pendingHoverFolderKey = ""\n    }\n    if (window.activeFolderKey === key) {\n      window.activeFolderSlotHovered = false\n      if (window.activeFolderMode === "hover") folderCloseTimer.restart()\n    }\n  }\n\n  Timer {\n    id: folderHoverOpenTimer\n    interval: 160\n    repeat: false\n    onTriggered: {\n      if (!window.pendingHoverFolderKey || window.dragging || window.menuOpen) return\n      if (window.activeFolderKey && window.activeFolderMode === "click") return\n      window.activeFolderRect = window.pendingHoverFolderRect\n      window.activeFolderMode = "hover"\n      window.activeFolderKey = window.pendingHoverFolderKey\n      window.pendingHoverFolderKey = ""\n      if (window.autohide) window.revealed = true\n    }\n  }\n\n  Timer {\n    id: folderCloseTimer\n    interval: 220\n    repeat: false\n    onTriggered: {\n      if (window.activeFolderMode === "hover" && !window.activeFolderSlotHovered && !window.folderPopoverHovered) {\n        window.activeFolderKey = ""\n        if (window.autohide) hideTimer.restart()\n      }\n    }\n  }\n\n' + "  onWorkspaceIdChanged: {\n    closeFolder()\n    if (dock) dock.readMode(workspaceId)\n  }\n",
        "DockWindow.qml folder hover/click state")

replace("  readonly property bool menuOpen: menuItem !== null || settingsMenu\n",
        "  readonly property bool menuOpen: menuItem !== null || settingsMenu\n"
        "  readonly property bool folderOpen: activeFolderKey !== \"\"\n",
        "DockWindow.qml folderOpen property")

replace("  readonly property bool contentShown: shown && !tucked\n",
        "  readonly property bool contentShown: shown && !tucked\n"
        "  readonly property real bodyWidth: body.width\n"
        "  readonly property real bodyHeight: body.height\n",
        "DockWindow.qml body dimensions")

replace("  readonly property bool tucked: autohide && !(revealed || menuOpen || dragging || movingDock || holdOpen || insertIndex >= 0)\n",
        "  readonly property bool tucked: autohide && !(revealed || menuOpen || folderOpen || dragging || movingDock || holdOpen || insertIndex >= 0)\n",
        "DockWindow.qml folder keeps dock out")

replace("      if (!bodyHover.hovered && !edgeHover.hovered && !window.menuOpen && !window.dragging && !window.movingDock && !window.holdOpen) window.revealed = false\n",
        "      if (!bodyHover.hovered && !edgeHover.hovered && !window.menuOpen && !window.folderOpen && !window.dragging && !window.movingDock && !window.holdOpen) window.revealed = false\n",
        "DockWindow.qml hide timer preserves folder")

replace("  onShownChanged: {\n    if (shown) return\n    closeMenu()\n    endMove()\n",
        "  onShownChanged: {\n    if (shown) return\n    closeMenu()\n    closeFolder()\n    endMove()\n",
        "DockWindow.qml close folder when hidden")

# Close open folders when the dock moves or a menu opens.
replace("  onWorkspaceIdChanged: {\n    closeFolder()\n    if (dock) dock.readMode(workspaceId)\n  }\n",
        "  Connections {\n    target: window\n    function onPositionChanged() { window.closeFolder() }\n  }\n\n  onWorkspaceIdChanged: {\n    closeFolder()\n    if (dock) dock.readMode(workspaceId)\n  }\n",
        "DockWindow.qml folder closes on edge move")

replace("  function openMenu(item, slot) {\n    window.settingsMenu = false\n",
        "  function openMenu(item, slot) {\n    closeFolder()\n    window.settingsMenu = false\n",
        "DockWindow.qml folder closes on app menu")

replace("  function openSettingsMenu(slot) {\n    window.menuItem = null\n",
        "  function openSettingsMenu(slot) {\n    closeFolder()\n    window.menuItem = null\n",
        "DockWindow.qml folder closes on settings menu")

# AppSlot folder rendering and interaction.
replace("    readonly property var modelData: window.dock ? window.dock.itemFor(key) : null\n"
        "    readonly property bool launching:",
        "    readonly property var modelData: window.dock ? window.dock.itemFor(key) : null\n"
        '    readonly property bool isFolder: !!window.dock && window.dock.isFolderItem(modelData)\n    readonly property bool folderActive: isFolder && window.activeFolderKey === key\n' +
        "    readonly property bool launching:",
        "DockWindow.qml AppSlot folder flags")

replace("    property real pulse: 1\n\n    // Slots between where the dragged app was and where it would land step\n",
        "    property real pulse: 1\n\n"
        '    onHoveredChanged: {\n      if (!appSlot.isFolder) return\n      if (appSlot.hovered) window.folderSlotHoverEntered(appSlot.key, appSlot)\n      else window.folderSlotHoverExited(appSlot.key)\n    }\n\n' +
        "    // Slots between where the dragged app was and where it would land step\n",
        "DockWindow.qml AppSlot folder hover")

replace('      if (event.button === Qt.RightButton) {\n        window.openMenu(appSlot.modelData, appSlot)\n        return\n      }\n      window.closeMenu()\n      if (event.button === Qt.MiddleButton) window.dock.launch(appSlot.modelData)\n      else window.dock.activate(appSlot.modelData)\n', '      if (event.button === Qt.RightButton) {\n        window.closeFolder()\n        window.openMenu(appSlot.modelData, appSlot)\n        return\n      }\n      window.closeMenu()\n      if (appSlot.isFolder) {\n        if (window.activeFolderKey === appSlot.key && window.activeFolderMode === "click") {\n          window.closeFolder()\n        } else {\n          window.openFolder(appSlot.key, appSlot, "click")\n        }\n        return\n      }\n      window.closeFolder()\n      if (event.button === Qt.MiddleButton) window.dock.launch(appSlot.modelData)\n      else window.dock.activate(appSlot.modelData)\n', "DockWindow.qml AppSlot folder click")
replace('    // Apps are drawn in full, running or not, and one that is starting pulses.\n    AppIcon {\n      x: window.leftInset + window.iconInset\n      y: window.topInset + window.iconInset\n      width: window.iconSize\n      height: window.iconSize\n      source: window.dock && appSlot.modelData ? window.dock.iconFor(appSlot.modelData) : ""\n      opacity: appSlot.launching ? appSlot.pulse : 1\n      transform: Translate {\n        x: window.vertical ? 0 : appSlot.displayedShift\n        y: window.vertical ? appSlot.displayedShift : 0\n      }\n      scale: appSlot.lifted || appSlot.hovered ? 1.15 : 1\n      transformOrigin: window.popOrigin\n\n      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }\n    }\n\n', '    // Apps are drawn in full, running or not, and one that is starting pulses.\n    AppIcon {\n      visible: !appSlot.isFolder\n      x: window.leftInset + window.iconInset\n      y: window.topInset + window.iconInset\n      width: window.iconSize\n      height: window.iconSize\n      source: window.dock && appSlot.modelData && !appSlot.isFolder ? window.dock.iconFor(appSlot.modelData) : ""\n      opacity: appSlot.launching ? appSlot.pulse : 1\n      transform: Translate {\n        x: window.vertical ? 0 : appSlot.displayedShift\n        y: window.vertical ? appSlot.displayedShift : 0\n      }\n      scale: appSlot.lifted || appSlot.hovered ? 1.15 : 1\n      transformOrigin: window.popOrigin\n\n      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }\n    }\n\n    // iOS-style folder container icon.\n    FolderIcon {\n      visible: appSlot.isFolder\n      x: window.leftInset + window.iconInset\n      y: window.topInset + window.iconInset\n      width: window.iconSize\n      height: window.iconSize\n      dock: window.dock\n      folderItem: appSlot.modelData\n      active: appSlot.folderActive\n      dockPosition: window.position\n      opacity: appSlot.launching ? appSlot.pulse : 1\n      transform: Translate {\n        x: window.vertical ? 0 : appSlot.displayedShift\n        y: window.vertical ? appSlot.displayedShift : 0\n      }\n      scale: appSlot.lifted || appSlot.hovered || appSlot.folderActive ? 1.15 : 1\n      transformOrigin: window.popOrigin\n\n      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }\n    }\n\n', "DockWindow.qml AppSlot folder icon")

# Menu and submenu rows.
replace("    readonly property var item: window.menuItem\n"
        "    readonly property bool hasEntry:",
        "    readonly property var item: window.menuItem\n"
        "    readonly property bool isFolder: !!item && !!window.dock && window.dock.isFolderItem(item)\n"
        "    readonly property bool hasEntry:",
        "DockWindow.qml menu isFolder")

replace("      PopupMenuRow {\n        visible: menu.hasEntry && menu.running\n",
        '      PopupMenuRow {\n        visible: window.settingsMenu\n        text: "New Folder"\n        onTriggered: {\n          var key = window.dock ? window.dock.createFolder("New Folder", []) : ""\n          window.closeMenu()\n          if (key) {\n            Qt.callLater(function() {\n              window.openFolderByKey(key, true)\n              folderPopover.startRename()\n            })\n          }\n        }\n      }\n\n' + '      // Folder slot context menu.\n      PopupMenuRow {\n        visible: menu.isFolder\n        text: "Open Folder"\n        onTriggered: {\n          var key = menu.item ? menu.item.key : ""\n          var slot = window.menuSlot\n          window.closeMenu()\n          if (key) window.openFolder(key, slot, "click")\n        }\n      }\n\n      PopupMenuRow {\n        visible: menu.isFolder\n        text: "Rename Folder"\n        onTriggered: {\n          var key = menu.item ? menu.item.key : ""\n          var slot = window.menuSlot\n          window.closeMenu()\n          if (key) {\n            window.openFolder(key, slot, "click")\n            folderPopover.startRename()\n          }\n        }\n      }\n\n      PopupMenuRow {\n        visible: menu.isFolder\n        text: "Manage Apps…"\n        onTriggered: {\n          var key = menu.item ? menu.item.key : ""\n          var slot = window.menuSlot\n          window.closeMenu()\n          if (key) {\n            window.openFolder(key, slot, "click")\n            folderPopover.startManage()\n          }\n        }\n      }\n\n      PopupMenuRow {\n        visible: menu.isFolder\n        text: "Ungroup Folder"\n        onTriggered: {\n          var key = menu.item ? menu.item.key : ""\n          window.closeMenu()\n          if (key && window.dock) window.dock.ungroupFolder(key)\n        }\n      }\n\n      PopupMenuRow {\n        visible: menu.isFolder\n        text: Commons.I18n.t("dock.removeFromDock")\n        onTriggered: {\n          var key = menu.item ? menu.item.key : ""\n          window.closeMenu()\n          if (key && window.dock) window.dock.deleteFolder(key)\n        }\n      }\n\n' + "      PopupMenuRow {\n        visible: menu.hasEntry && menu.running\n",
        "DockWindow.qml menu folder actions")

replace("      PopupMenuRow {\n        visible: menu.hasEntry\n        text: menu.item && menu.item.pinned ?",
        '      PopupMenuRow {\n        id: addToFolderRow\n        visible: menu.hasEntry\n        text: "Add to Folder"\n        submenu: true\n        submenuBefore: window.submenuBefore\n        highlighted: window.openSubmenu === "folder"\n        onHoveredChanged: if (hovered) window.openSubmenu = "folder"\n        onTriggered: window.openSubmenu = "folder"\n      }\n\n' + "      PopupMenuRow {\n        visible: menu.hasEntry\n        text: menu.item && menu.item.pinned ?",
        "DockWindow.qml add to folder row")

replace("      : window.openSubmenu === \"background\" ? backgroundRow\n      : null\n",
        "      : window.openSubmenu === \"background\" ? backgroundRow\n"
        "      : window.openSubmenu === \"folder\" ? addToFolderRow\n"
        "      : null\n",
        "DockWindow.qml folder submenu anchor")

replace("    visible: menu.visible && window.settingsMenu && !!row\n",
        "    visible: menu.visible && (window.settingsMenu || window.openSubmenu === \"folder\") && !!row\n",
        "DockWindow.qml folder submenu visible")

tail = "    }\n  }\n}\n"
replace(tail,
        '      Repeater {\n        model: window.openSubmenu === "folder" && window.dock ? window.dock.folders : []\n\n        delegate: PopupMenuRow {\n          required property var modelData\n\n          visible: window.openSubmenu === "folder"\n          text: modelData.name\n          onTriggered: {\n            var appKey = menu.item ? menu.item.key : ""\n            var folderKey = DockModel.folderKey(modelData.id)\n            window.closeMenu()\n            if (window.dock && appKey && folderKey) window.dock.addAppToFolder(folderKey, appKey)\n          }\n        }\n      }\n\n      PopupMenuRow {\n        visible: window.openSubmenu === "folder"\n        text: "New Folder…"\n        onTriggered: {\n          var appKey = menu.item ? menu.item.key : ""\n          window.closeMenu()\n          if (window.dock && appKey) {\n            var key = window.dock.createFolder("New Folder", [appKey])\n            if (key) {\n              Qt.callLater(function() {\n                window.openFolderByKey(key, true)\n                folderPopover.startRename()\n              })\n            }\n          }\n        }\n      }\n' + "    }\n  }\n\n" + '  FolderPopover {\n    id: folderPopover\n    screen: window.screen\n    dock: window.dock\n    dockWindow: window\n    folderKey: window.activeFolderKey\n    open: window.contentShown && window.folderOpen\n    openMode: window.activeFolderMode\n    anchorRect: window.activeFolderRect\n    onRequestClose: window.closeFolder()\n    onHoverChanged: function(hovered) {\n      window.folderPopoverHovered = hovered\n      if (hovered) folderCloseTimer.stop()\n      else if (window.activeFolderMode === "hover") folderCloseTimer.restart()\n    }\n  }\n' + "}\n",
        "DockWindow.qml folder submenu and popover")

fp.write_text(s, encoding="utf-8")
print("DockWindow.qml folder support written")
