import sys

root = sys.argv[1]
fp = root + "/shell/Ui/OverlayWindow.qml"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Upstream #22906: Qt can configure a window but fail to submit its first
# buffer, leaving an overlay permanently missing after an EGL failure. Recover
# only when this process logged an EGL failure during this open and the session
# is unlocked.
edit("""import Quickshell.Hyprland
import Quickshell.Wayland
""",
     """import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
""",
     "overlay imports Quickshell.Io")

edit("""  onDevicePixelRatioChanged: if (shown) Hyprland.refreshMonitors()
""",
     """  onDevicePixelRatioChanged: if (shown) Hyprland.refreshMonitors()

  // Qt can configure a window but fail to submit its first buffer. Hyprland
  // sends openlayer only once it maps, so healthy opens never run a probe.
  property double awaitingMapSince: 0
  onVisibleChanged: awaitingMapSince = visible ? Date.now() : 0

  Connections {
    target: Hyprland
    enabled: window.awaitingMapSince > 0
    function onRawEvent(event) {
      if (event.name === "openlayer" && event.data === window.WlrLayershell.namespace)
        window.awaitingMapSince = 0
    }
  }

  Timer {
    interval: 2000
    running: window.awaitingMapSince > 0 && !presentFailure.running && presentFailure.since !== window.awaitingMapSince
    onTriggered: {
      presentFailure.since = window.awaitingMapSince
      presentFailure.running = true
    }
  }

  // A slow map alone is harmless. Require a Wayland EGL failure from this
  // process during this open before asking hexciri-launch-shell to relaunch.
  Process {
    id: presentFailure
    property double since: 0
    command: ["journalctl", "--user", "-b", "-q", "-n1", "_PID=" + Quickshell.processId,
      "--since=@" + since / 1000, "--grep=qt[.]qpa[.]wayland.*: (eglSwapBuffers failed|Could not create EGL surface)"]
    onExited: function(code, status) {
      if (code !== 0 || status !== 0 || since !== window.awaitingMapSince) return
      var lock = Commons.IpcRegistry.handlerFor("lock")
      if (!lock || lock.isLocked() !== "false") return
      console.warn("Overlay failed to map after an EGL error, relaunching the shell")
      Qt.exit(1)
    }
  }
""",
     "overlay recovers a missing surface after an EGL failure")

print("overlay EGL recovery: %d edits applied" % changed)
