import sys

root = sys.argv[1]
fp = root + "/shell/plugins/background/Background.qml"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = """      function maybeStartReveal() {
        if (!incomingReady() || root.revealProgress >= 1 || maskReady) return
        Qt.callLater(function() {
          if (!incomingReady() || root.revealProgress >= 1 || maskReady) return
          root.startReveal(panel)
        })
      }
"""
new = """      readonly property bool incomingFailed: incomingFrame.status === Image.Error

      function maybeStartReveal() {
        if (!root.incomingBackground) return
        Qt.callLater(function() {
          if (!root.incomingBackground || root.revealProgress >= 1 || maskReady) return
          if (incomingReady()) {
            root.startReveal(panel)
          } else if (root.incomingBackground !== root.currentBackground && !root.isVideo(root.currentBackground)
                     && backgrounds.instances.every(other => other.incomingFailed)) {
            // The theme snapshot can expire before any screen decodes it.
            root.incomingBackground = root.currentBackground
          }
        })
      }
"""
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: Background retries real wallpaper on expired snapshot (#25180)")
elif "incomingFailed: incomingFrame.status === Image.Error" in s:
    print("Background snapshot retry: already present, skipping")
else:
    sys.exit("ERROR: Background maybeStartReveal anchor not found")
