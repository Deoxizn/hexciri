import QtQuick
import Quickshell
import Quickshell.Io

// The Hexciri wordmark, Devi's block art from the installer (logo.txt),
// drawn as text in the theme's accent, shaded into the same five bands
// the shutdown icon used (Logo.qml upstream): the top row lightest, the
// bottom row darkest. Six rows over 38 columns at a 0.6em advance,
// so the height is width * 6 / (38 * 0.6). Bigger than the
// terminal logo: the greeter draws it at up to 810px wide.
//
// Animated variant (unit 207): the rows reveal top-to-bottom with a
// TTFx "print" style fade-and-settle, driven by a one-shot
// NumberAnimation. The animation never gates input or login: it runs
// on load and the field is interactive from the first frame. A static
// fallback is used when HEXCIRI_GREETER_LOGO_STATIC=1 is set or the
// /var/lib/hexciri/login/logo-static flag exists (no animation, all
// rows shown immediately). Theme colors come from the same bands.
Item {
  id: logo

  property color color
  FileView {
    id: staticFlag
    path: "/var/lib/hexciri/login/logo-static"
    blockLoading: true
    printErrors: false
  }

  // Static fallback: skip the reveal animation entirely.
  readonly property bool staticMode: {
    if ((Quickshell.env("HEXCIRI_GREETER_LOGO_STATIC") ?? "") === "1") return true
    try { if (staticFlag.text().trim() === "1" || staticFlag.text().trim().toLowerCase() === "true") return true } catch (e) {}
    return false
  }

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

  // Reveal progress, 0 -> 1. Static mode starts (and stays) at 1.
  property real reveal: staticMode ? 1 : 0

  // Continuous, seamless loop: reveal in, brief hold, reveal out, repeat.
  // No pause between cycles; retriggered after display wake via startDelay.
  Timer {
    id: startDelay
    interval: 500
    running: !staticMode
    repeat: false
    onTriggered: revealLoop.start()
  }

  SequentialAnimation {
    id: revealLoop
    loops: Animation.Infinite
    running: false

    NumberAnimation {
      target: logo
      property: "reveal"
      from: 0
      to: 1
      duration: 1400
      easing.type: Easing.InOutCubic
    }
    PauseAnimation { duration: 600 }
    NumberAnimation {
      target: logo
      property: "reveal"
      from: 1
      to: 0
      duration: 900
      easing.type: Easing.InOutCubic
    }
    PauseAnimation { duration: 400 }
  }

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
        // TTFx "print" style: each row fades in as the reveal crosses
        // its slot, top to bottom.
        opacity: {
          var n = logo.rows.length
          var slot = (index + 1) / n
          var prev = index / n
          if (logo.reveal >= slot) return 1
          if (logo.reveal <= prev) return 0
          return (logo.reveal - prev) / (slot - prev)
        }
        color: logo.bands[logo.bandForRow[index]]

        transform: Translate {
          y: (1 - opacity) * 4
        }
      }
    }
  }
}
