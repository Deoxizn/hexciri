import QtQuick

// The Hexciri wordmark, Devi's block art from the installer (logo.txt),
// drawn as text in the theme's accent, shaded into the same five bands
// the shutdown icon used (Logo.qml upstream): the top row lightest, the
// bottom row darkest. Six rows over 38 columns at a 0.6em advance,
// so the height is width * 6 / (38 * 0.6). Bigger than the
// terminal logo: the greeter draws it at up to 810px wide.
Item {
  id: logo

  property color color

  readonly property int maxChars: 38
  readonly property real aspect: 6 / (maxChars * 0.6)
  readonly property real pixelSize: width / (maxChars * 0.6)

  // Same five-step lightness and saturation curve as upstream Logo.qml,
  // mapped onto this logo's 6 rows: row 0 band 0, row 1 band 1,
  // rows 2-3 band 2, row 4 band 3, row 5 band 4.
  readonly property var bands: {
    const h = color.hslHue < 0 ? 0 : color.hslHue
    const l = color.hslLightness
    const s = color.hslSaturation
    const mid = Math.max(0.45, Math.min(0.72, l))
    return [
      Qt.hsla(h, s, Math.min(0.92, mid + (1 - mid) * 0.62), 1),
      Qt.hsla(h, s, Math.min(0.84, mid + (1 - mid) * 0.30), 1),
      Qt.hsla(h, s, mid, 1),
      Qt.hsla(h, s * 0.65, Math.max(0.28, mid * 0.66), 1),
      Qt.hsla(h, s * 0.50, Math.max(0.18, mid * 0.38), 1)
    ]
  }
  readonly property var bandForRow: [0, 1, 2, 2, 3, 4]

  // The one font the splash uses (Splash.qml), at the same path.
  FontLoader {
    id: mono
    source: "file:///usr/share/fonts/noto/NotoSansMono-Regular.ttf"
  }

  readonly property var rows: [
      " ▄  █ ▄███▄      ▄  ▄█▄    ▄█ █▄▄▄▄ ▄█",
      "█   █ █▀   ▀ ▀▄   █ █▀ ▀▄  ██ █  ▄▀ ██",
      "██▀▀█ ██▄▄     █ ▀  █   ▀  ██ █▀▀▌  ██",
      "█   █ █▄   ▄▀ ▄ █   █▄  ▄▀ ▐█ █  █  ▐█",
      "   █  ▀███▀  █   ▀▄ ▀███▀   ▐   █    ▐",
      "  ▀           ▀                ▀"
  ]

  Column {
    anchors.fill: parent
    spacing: 0

    Repeater {
      model: logo.rows

      Text {
        required property int index
        required property string modelData

        // A row's height is exactly one em so the half-blocks tile
        // vertically without gaps.
        width: parent.width
        height: logo.pixelSize
        lineHeight: 1.0
        lineHeightMode: Text.FixedHeight
        text: modelData
        textFormat: Text.PlainText
        font.family: mono.name
        font.pixelSize: logo.pixelSize
        color: logo.bands[logo.bandForRow[index]]
      }
    }
  }
}
