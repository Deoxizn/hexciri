import QtQuick
import Quickshell
import Quickshell.Io

// Splash / greetd wordmark: prefers the published custom screensaver art
// (/var/lib/hexciri/login/logo.txt on the live login screen, or
// /usr/lib/hexciri-splash/logo.txt baked into the dracut initramfs), falling
// back to Devi's default HEXCIRI block art (logo.txt) when absent or empty.
// Drawn in the theme's accent shaded into five bands from top to bottom.
//
// Animated variant (unit 207): rows reveal top-to-bottom with a TTFx "print"
// style fade-and-settle, driven by a one-shot NumberAnimation. The animation
// never gates input or login. A static fallback is used when
// HEXCIRI_GREETER_LOGO_STATIC=1 is set or /var/lib/hexciri/login/logo-static
// exists.
Item {
  id: logo

  property color color
  FileView {
    id: staticFlag
    path: "/var/lib/hexciri/login/logo-static"
    blockLoading: true
    printErrors: false
  }

  FileView {
    id: liveLogo
    path: "/var/lib/hexciri/login/logo.txt"
    blockLoading: true
    printErrors: false
  }

  FileView {
    id: initrdLogo
    path: "/usr/lib/hexciri-splash/logo.txt"
    blockLoading: true
    printErrors: false
  }

  // Static fallback: skip the reveal animation entirely.
  readonly property bool staticMode: {
    if ((Quickshell.env("HEXCIRI_GREETER_LOGO_STATIC") ?? "") === "1") return true
    try { if (staticFlag.text().trim() === "1" || staticFlag.text().trim().toLowerCase() === "true") return true } catch (e) {}
    return false
  }

  readonly property var defaultRows: [
      " ▄  █ ▄███▄      ▄  ▄█▄    ▄█ █▄▄▄▄ ▄█",
      "█   █ █▀   ▀ ▀▄   █ █▀ ▀▄  ██ █  ▄▀ ██",
      "██▀▀█ ██▄▄     █ ▀  █   ▀  ██ █▀▀▌  ██",
      "█   █ █▄   ▄▀ ▄ █   █▄  ▄▀ ▐█ █  █  ▐█",
      "   █  ▀███▀  █   ▀▄ ▀███▀   ▐   █    ▐",
      "  ▀           ▀                ▀"
  ]

  function parseLogo(raw) {
    if (!raw || typeof raw !== "string") return null
    const lines = raw.replace(/\r\n/g, "\n").replace(/\r/g, "\n").split("\n")
    // Strip leading/trailing completely blank lines while preserving internal spacing.
    while (lines.length > 0 && lines[0].trim() === "") lines.shift()
    while (lines.length > 0 && lines[lines.length - 1].trim() === "") lines.pop()
    if (lines.length === 0 || lines.length > 40) return null
    let maxW = 0
    for (let i = 0; i < lines.length; i++) {
      const w = [...lines[i]].length
      if (w > maxW) maxW = w
    }
    if (maxW === 0 || maxW > 200) return null
    return lines
  }

  readonly property var rows: {
    let custom = null
    try { custom = parseLogo(liveLogo.text()) } catch (e) {}
    if (custom) return custom
    try { custom = parseLogo(initrdLogo.text()) } catch (e) {}
    if (custom) return custom
    return defaultRows
  }

  readonly property int maxChars: {
    let maxW = 1
    for (let i = 0; i < rows.length; i++) {
      const w = [...rows[i]].length
      if (w > maxW) maxW = w
    }
    return maxW
  }
  readonly property real aspect: rows.length / (maxChars * 0.6)
  readonly property real pixelSize: width / (maxChars * 0.6)

  // Same five-step lightness and saturation curve as upstream Logo.qml.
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
  readonly property var bandForRow: {
    const n = rows.length
    if (n === 6) return [0, 1, 2, 2, 3, 4]
    const out = []
    for (let i = 0; i < n; i++) out.push(Math.min(4, Math.floor((i * 5) / Math.max(1, n))))
    return out
  }

  // The one font the splash uses (Splash.qml), at the same path.
  FontLoader {
    id: mono
    source: "file:///usr/share/fonts/noto/NotoSansMono-Regular.ttf"
  }

  // Reveal progress, 0 -> 1. Static mode starts (and stays) at 1.
  property real reveal: staticMode ? 1 : 0

  // Continuous, seamless loop: reveal in, brief hold, reveal out, repeat.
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
