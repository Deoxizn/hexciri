import sys

root = sys.argv[1]
fp = root + "/shell/plugins/lock/Service.qml"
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


edit('''import qs.Commons
import qs.Commons as Commons
import "FingerprintModel.js" as FingerprintModel
''',
     '''import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "FingerprintModel.js" as FingerprintModel
''',
     'lock Service: import qs.Ui for OsdCard')

edit('''  property var shell: null
  property string omarchyPath: ""
''',
     '''  property var shell: null
  property var publishSessionLocked: null
  property string omarchyPath: ""
''',
     'lock Service: publishSessionLocked property')

edit('''  readonly property bool locked: lockRequested || sessionLock.locked || sessionLock.secure

  // Decisions read the lock state afresh. A property binding that missed a change
''',
     '''  readonly property bool locked: lockRequested || sessionLock.locked || sessionLock.secure
  readonly property bool sessionLocked: locked || strandedLock
  function syncSessionLocked() {
    if (typeof publishSessionLocked === "function") publishSessionLocked(currentlyLocked() || strandedLock)
  }
  onSessionLockedChanged: syncSessionLocked()
  onLockRequestedChanged: syncSessionLocked()
  onPublishSessionLockedChanged: syncSessionLocked()

  // Decisions read the lock state afresh. A property binding that missed a change
''',
     'lock Service: publish sessionLocked changes')

edit('''        onWakeRequested: root.runWake()
        takeWakeKey: root.takeWakeKey
      }

      // Force a fresh Wayland/DRM frame commit on wake (recovers msm DPU
''',
     '''        onWakeRequested: root.runWake()
        takeWakeKey: root.takeWakeKey
      }

      OsdCard {
        id: lockOsd
        objectName: "lockOsdCard"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(67)
        shown: Commons.OsdState.opened && Commons.OsdState.sessionLocked
        visible: shown
      }

      // Force a fresh Wayland/DRM frame commit on wake (recovers msm DPU
''',
     'lock Service: OsdCard on the lock surface')

print("lock screen OSD wiring: %d edits applied" % changed)
