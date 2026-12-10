import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/plugins/lock/LockView.qml',
     '  property bool viewReady: false\n\n  readonly property string placeholderText: Commons.I18n.t("lock.enterPassword")\n',
     '  property bool viewReady: false\n\n  // shell.json\'s lock.style: "clock", "line" or "corner" add the time and the\n  // network and battery state around the field. Anything else is the plain lock.\n  property string style: "plain"\n  property int clockResyncs: 0\n\n\n  readonly property bool statusShown: ["clock", "line", "corner"].indexOf(style) !== -1\n\n  readonly property string placeholderText: Commons.I18n.t("lock.enterPassword")\n',
     'LockView: lock.style props'),
    ('shell/plugins/lock/LockView.qml',
     '    MouseArea {\n      anchors.fill: parent\n      hoverEnabled: true\n      onClicked: { root.wakeRequested(); root.forcePasswordFocus() }\n      onPositionChanged: root.wakeRequested()\n    }\n\n    BorderSurface {\n',
     '    MouseArea {\n      anchors.fill: parent\n      hoverEnabled: true\n      onClicked: { root.wakeRequested(); root.forcePasswordFocus() }\n      onPositionChanged: root.wakeRequested()\n    }\n\n    // Only while the lock shows: the preview\'s view exists all session, and\n    // its clock would otherwise tick behind a window nobody sees.\n    Loader {\n      objectName: "lockStatusLoader"\n      anchors.fill: parent\n      active: root.statusShown && root.loadBackground\n      sourceComponent: LockStatus {\n        style: root.style\n        clockResyncs: root.clockResyncs\n        fieldTop: inputField.y\n        fieldBottom: inputField.y + inputField.height\n        belowFieldOffset: fingerprintNotice.visible ? fingerprintNotice.height + 18 : 0\n      }\n    }\n\n    BorderSurface {\n',
     'LockView: status Loader'),
    ('shell/plugins/lock/LockView.qml',
     '    Text {\n      objectName: "fingerprintUnavailableNotice"\n',
     '    Text {\n      id: fingerprintNotice\n      objectName: "fingerprintUnavailableNotice"\n',
     'LockView: fingerprintNotice id'),
    ('shell/plugins/lock/Service.qml',
     '        backgroundVersion: root.backgroundVersion\n        fingerprintConfigured: root.fingerprintConfigured || root.fingerprintUnavailable\n',
     '        backgroundVersion: root.backgroundVersion\n        style: root.lockStyle\n        clockResyncs: root.clockResyncs\n        fingerprintConfigured: root.fingerprintConfigured || root.fingerprintUnavailable\n',
     'Service: lock view style passthrough'),
    ('shell/plugins/lock/Service.qml',
     '      backgroundVersion: root.backgroundVersion\n      fingerprintConfigured: root.fingerprintConfigured || root.fingerprintUnavailable\n',
     '      backgroundVersion: root.backgroundVersion\n      style: root.lockStyle\n      clockResyncs: root.clockResyncs\n      fingerprintConfigured: root.fingerprintConfigured || root.fingerprintUnavailable\n',
     'Service: preview view style passthrough'),
    ('shell/plugins/lock/Service.qml',
     '  readonly property string lockWallpaperUrl: lockWallpaperPath && !Util.isVideoPath(lockWallpaperPath)\n    ? Util.fileUrl(lockWallpaperPath) + (backgroundVersion ? "?v=" + backgroundVersion : "")\n    : ""\n\n  Variants {\n',
     '  readonly property string lockWallpaperUrl: lockWallpaperPath && !Util.isVideoPath(lockWallpaperPath)\n    ? Util.fileUrl(lockWallpaperPath) + (backgroundVersion ? "?v=" + backgroundVersion : "")\n    : ""\n\n  readonly property string lockStyle: {\n    var config = root.shell && root.shell.shellConfig ? root.shell.shellConfig.lock : null\n    return config && typeof config.style === "string" ? config.style : "plain"\n  }\n\n  // Counts system clock jumps (a resume, a set clock) for the views\' clock.\n  property int clockResyncs: 0\n\n  Variants {\n',
     'Service: lockStyle prop'),
    ('shell/plugins/lock/Service.qml',
     '    function preview(): string {\n      root.refreshBackground()\n      root.refreshFingerprintStatus()\n',
     '    // hexciri-clock-resync.service calls this when the system clock jumps.\n    function resync(): string {\n      root.clockResyncs++\n      return "ok"\n    }\n\n    function preview(): string {\n      root.refreshBackground()\n      root.refreshFingerprintStatus()\n',
     'Service: lock resync IPC'),
    ('etc/systemd/user/hexciri-clock-resync.service',
     'Description=Resync the bar clock after the system clock jumped\n',
     'Description=Restart the bar and lock clocks after the system clock jumped\n',
     'clock-resync: description'),
    ('etc/systemd/user/hexciri-clock-resync.service',
     'ExecStart=/usr/share/hexciri/bin/hexciri-shell -q pizza.dirty.clock resync\n',
     'ExecStart=/usr/share/hexciri/bin/hexciri-shell -q pizza.dirty.clock resync\nExecStart=/usr/share/hexciri/bin/hexciri-shell -q lock resync\n',
     'clock-resync: lock ExecStart'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 199: %d file edits applied" % len(changed))
