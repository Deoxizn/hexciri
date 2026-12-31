// Ported from coastalnotes' dock folders plugin (MIT License).
// Copyright (c) 2026 coastalnotes; original dock copyright David Heinemeier Hansson.
// Full license text: FOLDERS-LICENSE beside this file.
import QtQuick
import qs.Commons
import qs.Commons as Commons

// An iOS-style rounded container tile showing a 2x2 preview of up to four apps
// inside a dock folder, plus subtle running/active indicators.
Item {
  id: root

  property var dock: null
  property var folderItem: null
  property bool active: false
  property string dockPosition: "bottom"

  readonly property var folder: folderItem ? folderItem.folder : null
  readonly property var previewApps: {
    if (!root.dock || !root.folder) return []
    return root.dock.installedAppsForFolder(root.folder).slice(0, 4)
  }
  readonly property bool hasRunning: !!root.folderItem && Array.isArray(root.folderItem.windows) && root.folderItem.windows.length > 0
  readonly property real tileRadius: Math.max(Style.cornerRadius, Math.round(root.width * 0.24))
  readonly property real innerPad: Math.max(2, Math.round(root.width * 0.13))
  readonly property real cellGap: Math.max(1, Math.round(root.width * 0.08))
  readonly property real cellSize: Math.max(4, (root.width - root.innerPad * 2 - root.cellGap) / 2)

  // Outer glassy container tile matching Hexciri's active theme.
  Rectangle {
    id: tile
    anchors.fill: parent
    radius: root.tileRadius
    color: root.active
      ? Util.alpha(Commons.Color.popups.background, 0.94)
      : Util.alpha(Commons.Color.popups.background, 0.80)
    border.width: Math.max(1, Style.normalBorderWidth)
    border.color: root.active
      ? Util.alpha(Commons.Color.accent, 0.65)
      : Util.alpha(Commons.Color.popups.text, 0.24)

    Behavior on color { ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

    // Subtle inner top highlight for depth without distracting from the mini icons.
    Rectangle {
      anchors.fill: parent
      anchors.margins: 1
      radius: Math.max(0, tile.radius - 1)
      color: "transparent"
      border.width: 1
      border.color: Util.alpha(Commons.Color.popups.text, 0.08)
    }

    // 2x2 mini app icon grid.
    Grid {
      anchors.centerIn: parent
      columns: 2
      rowSpacing: root.cellGap
      columnSpacing: root.cellGap
      visible: root.previewApps.length > 0

      Repeater {
        model: root.previewApps

        delegate: Image {
          required property var modelData
          width: root.cellSize
          height: root.cellSize
          source: root.dock ? root.dock.iconForAppKey(modelData.key) : ""
          sourceSize: Qt.size(Math.ceil(root.cellSize * 2), Math.ceil(root.cellSize * 2))
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          smooth: true
          mipmap: true
        }
      }
    }

    // Empty folder fallback glyph.
    Text {
      anchors.centerIn: parent
      visible: root.previewApps.length === 0
      textFormat: Text.PlainText
      text: "󰉋"
      color: Util.alpha(Commons.Color.popups.text, 0.65)
      font.family: Style.font.family
      font.pixelSize: Math.round(root.width * 0.48)
    }
  }

  // Subtle accent dot indicating at least one app in the folder is running.
  Rectangle {
    visible: root.hasRunning
    width: Math.max(4, Math.round(root.width * 0.13))
    height: width
    radius: width / 2
    color: Commons.Color.accent
    x: root.dockPosition === "left" ? -width - 2
      : root.dockPosition === "right" ? root.width + 2
      : Math.round((root.width - width) / 2)
    y: root.dockPosition === "top" ? -height - 2
      : root.dockPosition === "bottom" ? root.height + 2
      : Math.round((root.height - height) / 2)
  }
}
