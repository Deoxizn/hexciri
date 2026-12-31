// Ported from coastalnotes' dock folders plugin (MIT License).
// Copyright (c) 2026 coastalnotes; original dock copyright David Heinemeier Hansson.
// Full license text: FOLDERS-LICENSE beside this file.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Floating iOS-style folder popover that opens on hover or click above/beside
// a dock folder slot. Uses PanelWindow so it can grow freely beyond the dock's
// own surface height and accept keyboard focus cleanly when click-opened.
PanelWindow {
  id: popover

  property var dock: null
  property var dockWindow: null
  property string folderKey: ""
  property bool open: false
  // "hover" keeps the popover passive so moving between dock and card never
  // steals focus; "click" grabs focus for Escape/outside-click/keyboard nav.
  property string openMode: "hover"
  // Anchor rect inside dockWindow.contentItem coordinates.
  property rect anchorRect: Qt.rect(0, 0, 0, 0)
  // "apps" | "rename" | "manage"
  property string mode: "apps"
  property int selectedIndex: -1
  property string searchText: ""
  property var appMenuEntry: null
  property point appMenuPoint: Qt.point(0, 0)

  readonly property bool containsMouse: cardHover.hovered
  readonly property var folderItem: dock && folderKey ? dock.itemFor(folderKey) : null
  readonly property var folder: folderItem ? folderItem.folder : (dock && folderKey ? dock.folderForKey(folderKey) : null)
  readonly property var apps: dock && folder ? dock.installedAppsForFolder(folder) : []
  readonly property string dockPosition: dockWindow ? dockWindow.position : "bottom"
  readonly property int gap: Style.spacing.sm
  readonly property int screenMargin: Style.spacing.md

  readonly property int iconSize: Math.round(42 * Style.fontScale)
  readonly property int tileWidth: Math.round(iconSize * 2.15)
  readonly property int tileHeight: iconSize + Style.spacing.sm + Math.ceil(labelMetrics.height) * 2 + Style.spacing.md * 2 + Style.space(6)
  readonly property int gridColumns: apps.length <= 4 ? 2 : (apps.length <= 9 ? 3 : 4)
  readonly property int gridGap: Style.spacing.sm
  readonly property int gridRows: Math.max(1, Math.ceil(apps.length / gridColumns))
  readonly property int innerWidth: mode === "manage"
    ? Style.space(280)
    : Math.max(Style.space(210), gridColumns * tileWidth + (gridColumns - 1) * gridGap)
  readonly property int maxBodyHeight: Math.max(Style.space(180), Math.round(height * 0.55))

  readonly property var filteredCatalog: {
    if (popover.mode !== "manage") return []
    var query = popover.searchText.trim().toLowerCase()
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (!entry || entry.noDisplay) continue
      var name = popover.dock && popover.dock.appLibrary ? popover.dock.appLibrary.entryName(entry) : String(entry.name || entry.id)
      var id = String(entry.id || "")
      if (query && name.toLowerCase().indexOf(query) < 0 && id.toLowerCase().indexOf(query) < 0) continue
      out.push({ key: id, name: name, inFolder: !!popover.folder && popover.folder.apps.indexOf(id) >= 0 })
    }
    out.sort(function(a, b) {
      if (a.inFolder !== b.inFolder) return a.inFolder ? -1 : 1
      return a.name.toLowerCase().localeCompare(b.name.toLowerCase())
    })
    return out
  }

  signal requestClose()
  signal hoverChanged(bool hovered)

  onContainsMouseChanged: hoverChanged(containsMouse)

  onOpenChanged: {
    if (!open) {
      appMenuEntry = null
      selectedIndex = -1
      if (mode !== "apps") {
        mode = "apps"
        searchText = ""
      }
      return
    }
    if (openMode === "click") {
      selectedIndex = apps.length > 0 ? 0 : -1
      Qt.callLater(function() {
        if (mode === "rename") {
          renameInput.text = folder ? folder.name : ""
          renameInput.selectAll()
          renameInput.forceActiveFocus()
        } else if (mode === "manage") {
          searchInput.forceActiveFocus()
        } else {
          keyFocus.forceActiveFocus()
        }
      })
    }
  }

  function startRename() {
    openMode = "click"
    mode = "rename"
    appMenuEntry = null
    renameInput.text = folder ? folder.name : ""
    Qt.callLater(function() {
      renameInput.selectAll()
      renameInput.forceActiveFocus()
    })
  }

  function commitRename() {
    var trimmed = renameInput.text.trim()
    if (trimmed && dock && folderKey) dock.renameFolder(folderKey, trimmed)
    mode = "apps"
    Qt.callLater(function() { keyFocus.forceActiveFocus() })
  }

  function startManage() {
    openMode = "click"
    mode = "manage"
    searchText = ""
    appMenuEntry = null
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function launchOrActivateApp(appKey, forceNew) {
    if (!dock || !appKey) return
    if (forceNew) dock.launchApp(appKey, folderItem)
    else dock.activateApp(appKey, folderItem)
    requestClose()
  }

  // Positioning using dockWindow's actual body rect so it aligns cleanly on
  // any dock edge and bar position.
  function anchorCenterX() {
    if (!dockWindow) return width / 2
    var bodyX = Math.round((width - dockWindow.bodyWidth) / 2)
    if (dockPosition === "left") return dockWindow.gap + dockWindow.slotSize
    if (dockPosition === "right") return width - dockWindow.gap - dockWindow.slotSize
    return bodyX + anchorRect.x + anchorRect.width / 2
  }

  function anchorCenterY() {
    if (!dockWindow) return height / 2
    var bodyY = Math.round((height - dockWindow.bodyHeight) / 2)
    if (dockPosition === "top") return dockWindow.gap + dockWindow.slotSize
    if (dockPosition === "bottom") return height - dockWindow.gap - dockWindow.slotSize
    return bodyY + anchorRect.y + anchorRect.height / 2
  }

  visible: open || card.opacity > 0.01
  color: "transparent"
  WlrLayershell.namespace: "hexciri-dock-folder"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: open && openMode === "click" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  mask: Region {
    item: popover.open ? card : null
  }

  HyprlandFocusGrab {
    active: popover.open && popover.openMode === "click"
    windows: popover.dockWindow ? [popover, popover.dockWindow] : [popover]
    onCleared: popover.requestClose()
  }

  // Keep layout direction synced with the active Hexciri language.
  Binding { target: popover.contentItem; property: "LayoutMirroring.enabled"; value: Commons.I18n.rightToLeft }
  Binding { target: popover.contentItem; property: "LayoutMirroring.childrenInherit"; value: true }

  FontMetrics {
    id: labelMetrics
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
  }

  BorderSurface {
    id: card

    readonly property int cardPad: Style.spacing.lg
    readonly property int targetWidth: popover.innerWidth + cardPad * 2 + contentLeftInset + contentRightInset - padding * 2
    readonly property int targetHeight: Math.min(
      popover.height - popover.screenMargin * 2,
      mainColumn.implicitHeight + cardPad * 2
    )

    width: Math.max(Style.space(220), popover.innerWidth + cardPad * 2)
    height: targetHeight
    padding: cardPad
    radius: Math.max(Style.cornerRadius, Style.space(12))
    color: Commons.Color.popups.background
    texture: Border.texture("popups")
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)

    x: {
      if (popover.dockPosition === "left") return popover.anchorCenterX() + popover.gap
      if (popover.dockPosition === "right") return popover.anchorCenterX() - popover.gap - width
      return Math.max(popover.screenMargin, Math.min(popover.width - width - popover.screenMargin, Math.round(popover.anchorCenterX() - width / 2)))
    }
    y: {
      if (popover.dockPosition === "top") return popover.anchorCenterY() + popover.gap
      if (popover.dockPosition === "bottom") return popover.anchorCenterY() - popover.gap - height
      return Math.max(popover.screenMargin, Math.min(popover.height - height - popover.screenMargin, Math.round(popover.anchorCenterY() - height / 2)))
    }

    opacity: popover.open ? 1 : 0
    scale: popover.open ? 1 : 0.95
    transformOrigin: popover.dockPosition === "top" ? Item.Top
      : popover.dockPosition === "left" ? Item.Left
      : popover.dockPosition === "right" ? Item.Right
      : Item.Bottom

    Behavior on opacity {
      NumberAnimation {
        duration: Style.duration(popover.open ? 180 : 120)
        easing.type: Easing.OutCubic
      }
    }
    Behavior on scale {
      NumberAnimation {
        duration: Style.duration(popover.open ? 180 : 120)
        easing.type: Easing.Bezier
        easing.bezierCurve: Style.easeOut
      }
    }

    HoverHandler {
      id: cardHover
    }

    // Keyboard navigation when click-opened.
    Item {
      id: keyFocus
      focus: popover.open && popover.openMode === "click" && popover.mode === "apps"

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          if (popover.appMenuEntry) popover.appMenuEntry = null
          else popover.requestClose()
          event.accepted = true
          return
        }
        var count = popover.apps.length
        if (count <= 0) return
        var cols = popover.gridColumns
        if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
          popover.selectedIndex = popover.selectedIndex < 0 ? 0 : Math.min(count - 1, popover.selectedIndex + 1)
          event.accepted = true
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
          popover.selectedIndex = popover.selectedIndex < 0 ? 0 : Math.max(0, popover.selectedIndex - 1)
          event.accepted = true
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
          popover.selectedIndex = popover.selectedIndex < 0 ? 0 : Math.min(count - 1, popover.selectedIndex + cols)
          event.accepted = true
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
          popover.selectedIndex = popover.selectedIndex < 0 ? 0 : Math.max(0, popover.selectedIndex - cols)
          event.accepted = true
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) && popover.selectedIndex >= 0 && popover.selectedIndex < count) {
          popover.launchOrActivateApp(popover.apps[popover.selectedIndex].key, (event.modifiers & Qt.ShiftModifier) !== 0)
          event.accepted = true
        }
      }
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: popover.appMenuEntry = null
      z: -1
    }

    Column {
      id: mainColumn
      x: card.contentLeftInset
      y: card.contentTopInset
      width: card.width - card.contentLeftInset - card.contentRightInset
      spacing: Style.spacing.sm

      // Header: folder title (click to rename) + action button.
      Item {
        id: header
        width: parent.width
        height: Math.max(Style.space(26), Style.font.subtitle + Style.spacing.xs * 2)

        Text {
          id: titleText
          visible: popover.mode !== "rename"
          anchors.left: parent.left
          anchors.right: headerActions.left
          anchors.rightMargin: Style.spacing.xs
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: popover.folder ? popover.folder.name : "Folder"
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
          elide: Text.ElideRight

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            onClicked: popover.startRename()
          }
        }

        Rectangle {
          visible: popover.mode === "rename"
          anchors.left: parent.left
          anchors.right: headerActions.left
          anchors.rightMargin: Style.spacing.xs
          anchors.verticalCenter: parent.verticalCenter
          height: parent.height
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.popups.text, 0.08)
          border.width: 1
          border.color: Commons.Color.accent

          TextInput {
            id: renameInput
            anchors.fill: parent
            anchors.leftMargin: Style.spacing.xs
            anchors.rightMargin: Style.spacing.xs
            verticalAlignment: TextInput.AlignVCenter
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(Commons.Color.accent, 0.45)
            selectedTextColor: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            maximumLength: 40
            clip: true
            onAccepted: popover.commitRename()
            Keys.onEscapePressed: {
              popover.mode = "apps"
              Qt.callLater(function() { keyFocus.forceActiveFocus() })
            }
          }
        }

        Row {
          id: headerActions
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.spacing.xxs

          Rectangle {
            width: header.height
            height: header.height
            radius: Style.cornerRadius
            color: actionMouse.containsMouse ? Style.hoverFill : "transparent"

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: popover.mode === "manage" ? "✓" : (popover.mode === "rename" ? "✓" : "+")
              color: popover.mode === "apps" ? Util.alpha(Commons.Color.popups.text, 0.78) : Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            MouseArea {
              id: actionMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (popover.mode === "rename") popover.commitRename()
                else if (popover.mode === "manage") {
                  popover.mode = "apps"
                  Qt.callLater(function() { keyFocus.forceActiveFocus() })
                } else popover.startManage()
              }
            }
          }
        }
      }

      // Subtle divider.
      Rectangle {
        width: parent.width
        height: 1
        color: Util.alpha(Commons.Color.popups.text, 0.12)
      }

      // Normal app grid mode.
      Item {
        visible: popover.mode === "apps"
        width: parent.width
        implicitHeight: popover.apps.length > 0 ? appGrid.implicitHeight : emptyState.implicitHeight

        Grid {
          id: appGrid
          visible: popover.apps.length > 0
          anchors.horizontalCenter: parent.horizontalCenter
          columns: popover.gridColumns
          rowSpacing: popover.gridGap
          columnSpacing: popover.gridGap

          Repeater {
            model: popover.apps

            delegate: Rectangle {
              id: tile
              required property var modelData
              required property int index

              readonly property var appWindows: popover.dock && popover.folderItem
                ? popover.dock.windowsForApp(popover.folderItem, modelData.key)
                : []
              readonly property bool running: appWindows.length > 0
              readonly property bool launching: !!popover.dock && popover.dock.isAppLaunching(modelData.key)
              readonly property bool selected: popover.selectedIndex === index

              width: popover.tileWidth
              height: popover.tileHeight
              radius: Math.max(Style.cornerRadius, Style.space(8))
              color: tileMouse.containsMouse || selected ? Style.hoverFill : "transparent"

              Behavior on color { ColorAnimation { duration: Style.duration(100); easing.type: Easing.OutCubic } }

              Column {
                anchors.centerIn: parent
                width: parent.width - Style.spacing.xs * 2
                spacing: Style.spacing.sm

                Item {
                  width: popover.iconSize
                  height: popover.iconSize
                  anchors.horizontalCenter: parent.horizontalCenter
                  scale: tileMouse.pressed ? 0.94 : (tileMouse.containsMouse ? 1.08 : 1)
                  opacity: tile.launching ? 0.65 : 1

                  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

                  Image {
                    anchors.fill: parent
                    source: popover.dock ? popover.dock.iconForAppKey(tile.modelData.key) : ""
                    sourceSize: Qt.size(popover.iconSize * 2, popover.iconSize * 2)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    mipmap: true
                  }
                }

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: tile.modelData.name
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.Wrap
                  maximumLineCount: 2
                  elide: Text.ElideRight
                }
              }

              // Running indicator dot anchored neatly at the bottom center of the tile.
              Rectangle {
                visible: tile.running
                width: Math.max(5, Style.space(5))
                height: width
                radius: width / 2
                color: Commons.Color.accent
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.space(4)
              }

              MouseArea {
                id: tileMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                onEntered: popover.selectedIndex = tile.index
                onClicked: function(event) {
                  if (event.button === Qt.RightButton) {
                    var pt = tile.mapToItem(card, event.x, event.y)
                    popover.openMode = "click"
                    popover.appMenuEntry = tile.modelData
                    popover.appMenuPoint = pt
                    return
                  }
                  popover.appMenuEntry = null
                  popover.launchOrActivateApp(tile.modelData.key, event.button === Qt.MiddleButton)
                }
              }
            }
          }
        }

        Text {
          id: emptyState
          visible: popover.apps.length === 0
          width: parent.width
          topPadding: Style.spacing.lg
          bottomPadding: Style.spacing.lg
          textFormat: Text.PlainText
          text: "No apps yet. Click + to add apps."
          color: Util.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
        }
      }

      // Manage apps mode: search + toggle installed apps in/out of the folder.
      Column {
        visible: popover.mode === "manage"
        width: parent.width
        spacing: Style.spacing.xs

        Rectangle {
          width: parent.width
          height: Math.max(Style.space(30), Style.font.body + Style.spacing.xs * 2)
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.popups.text, 0.08)
          border.width: 1
          border.color: searchInput.activeFocus ? Commons.Color.accent : Util.alpha(Commons.Color.popups.text, 0.16)

          Text {
            visible: searchInput.text.length === 0
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Style.spacing.sm
            textFormat: Text.PlainText
            text: "Search apps…"
            color: Util.alpha(Commons.Color.popups.text, 0.45)
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          TextInput {
            id: searchInput
            anchors.fill: parent
            anchors.leftMargin: Style.spacing.sm
            anchors.rightMargin: Style.spacing.sm
            verticalAlignment: TextInput.AlignVCenter
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(Commons.Color.accent, 0.45)
            selectedTextColor: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            clip: true
            onTextChanged: popover.searchText = text
            Keys.onEscapePressed: {
              if (text.length > 0) text = ""
              else {
                popover.mode = "apps"
                Qt.callLater(function() { keyFocus.forceActiveFocus() })
              }
            }
          }
        }

        ListView {
          width: parent.width
          height: Math.min(popover.maxBodyHeight, Math.max(Style.space(120), contentHeight))
          clip: true
          model: popover.filteredCatalog

          delegate: Rectangle {
            id: pickRow
            required property var modelData
            width: ListView.view.width
            height: Style.spacing.popupRowHeight + Style.space(4)
            radius: Style.cornerRadius
            color: pickMouse.containsMouse ? Style.hoverFill : "transparent"

            Row {
              anchors.fill: parent
              anchors.leftMargin: Style.spacing.xs
              anchors.rightMargin: Style.spacing.xs
              spacing: Style.spacing.sm

              Image {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(20 * Style.fontScale)
                height: width
                source: popover.dock ? popover.dock.iconForAppKey(pickRow.modelData.key) : ""
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Math.round(20 * Style.fontScale) - Style.spacing.sm * 2 - Style.space(18)
                textFormat: Text.PlainText
                text: pickRow.modelData.name
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(18)
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: pickRow.modelData.inFolder ? "✓" : ""
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
              }
            }

            MouseArea {
              id: pickMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (!popover.dock || !popover.folderKey) return
                if (pickRow.modelData.inFolder) popover.dock.removeAppFromFolder(popover.folderKey, pickRow.modelData.key, false)
                else popover.dock.addAppToFolder(popover.folderKey, pickRow.modelData.key)
              }
            }
          }
        }
      }
    }

    // Inline right-click menu for an app inside the folder.
    BorderSurface {
      id: appMenu
      readonly property var appWindows: popover.appMenuEntry && popover.dock && popover.folderItem
        ? popover.dock.windowsForApp(popover.folderItem, popover.appMenuEntry.key)
        : []
      visible: popover.open && popover.mode === "apps" && !!popover.appMenuEntry
      width: Math.max(Style.space(150), appMenuColumn.implicitWidth) + padding * 2
      height: appMenuColumn.implicitHeight + padding * 2
      padding: Style.spacing.xs
      radius: Style.cornerRadius
      color: Commons.Color.popups.background
      texture: Border.texture("popups")
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
      x: Math.max(Style.spacing.xs, Math.min(card.width - width - Style.spacing.xs, popover.appMenuPoint.x))
      y: Math.max(Style.spacing.xs, Math.min(card.height - height - Style.spacing.xs, popover.appMenuPoint.y))
      z: 10

      Column {
        id: appMenuColumn
        x: appMenu.contentLeftInset
        y: appMenu.contentTopInset
        width: appMenu.width - appMenu.contentLeftInset - appMenu.contentRightInset

        PopupMenuRow {
          text: appMenu.appWindows.length > 0 ? "New window" : "Open"
          onTriggered: {
            var key = popover.appMenuEntry ? popover.appMenuEntry.key : ""
            popover.appMenuEntry = null
            popover.launchOrActivateApp(key, true)
          }
        }

        PopupMenuRow {
          text: "Move out to dock"
          onTriggered: {
            var key = popover.appMenuEntry ? popover.appMenuEntry.key : ""
            popover.appMenuEntry = null
            if (popover.dock && popover.folderKey && key)
              popover.dock.removeAppFromFolder(popover.folderKey, key, true)
          }
        }

        PopupMenuRow {
          visible: appMenu.appWindows.length > 0
          text: "Quit"
          onTriggered: {
            var key = popover.appMenuEntry ? popover.appMenuEntry.key : ""
            popover.appMenuEntry = null
            if (popover.dock && popover.folderItem && key)
              popover.dock.quitApp(key, popover.folderItem)
          }
        }
      }
    }
  }
}
