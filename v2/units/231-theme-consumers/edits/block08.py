import os
import sys

root = sys.argv[1]
fp = os.path.join(root, "shell/plugins/background/Background.qml")
with open(fp, encoding="utf-8") as f:
    s = f.read()

old = """  // Inline components do not see this file's ids, so each one is handed the service.
  component DesktopClicks: MouseArea {
    required property var service
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onDoubleClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) service.openThemeSwitcher()
      else service.openSelector()
      mouse.accepted = true
    }
  }
}
"""
new = """  // What lies on every wallpaper, still or video.
  // Inline components do not see this file's ids, so each one is handed the service.
  component DesktopClicks: MouseArea {
    required property var service
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onDoubleClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) service.openThemeSwitcher()
      else service.openSelector()
      mouse.accepted = true
    }

    // The bar's color, carried around the desktop by a theme's [bar] frame.
    Rectangle {
      anchors.fill: parent
      visible: border.width > 0
      color: "transparent"
      border { width: Style.bar.frame; color: Commons.Color.bar.background }
    }
  }
}
"""
if "carried around the desktop by a theme's [bar] frame" in s:
    print("Background.qml bar frame already present, skipping")
elif s.count(old) != 1:
    sys.exit("ERROR: Background DesktopClicks anchor occurs %d times, want 1" % s.count(old))
else:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    print("patched: Background.qml carries the bar frame around the desktop")
