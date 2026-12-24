import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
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


edit('shell/plugins/notifications/Service.qml',
     "    if (!liveKeys[key]) return\n    delete liveKeys[key]\n    held = held.filter(function(heldKey) { return heldKey !== key })\n  }\n\n  // One clock the cards' relative times hang off, rather than a timer per card.\n",
     "    if (!liveKeys[key]) return\n    delete liveKeys[key]\n    held = held.filter(function(heldKey) { return heldKey !== key })\n    if (service.pendingStorageAlerts && !service.destroying && Object.keys(service.pendingStorageAlerts).length > 0)\n      Qt.callLater(service.flushPendingStorageAlerts)\n  }\n\n  // One clock the cards' relative times hang off, rather than a timer per card.\n",
     'shell/plugins/notifications/Service.qml hunk 1')

edit('shell/plugins/notifications/Service.qml',
     '\n  Component.onCompleted: storePrepare.running = true\n  // A reload or a clean exit inside the save delay still writes.\n  Component.onDestruction: flushStore(true)\n\n  function restoreRows(rows, replay) {\n    // Restore is oldest first; history is newest first. Both insert at zero.\n',
     '\n  Component.onCompleted: storePrepare.running = true\n  // A reload or a clean exit inside the save delay still writes.\n  property bool destroying: false\n  Component.onDestruction: {\n    destroying = true\n    storageRestartTimer.stop()\n    flushStore(true)\n  }\n\n  function restoreRows(rows, replay) {\n    // Restore is oldest first; history is newest first. Both insert at zero.\n',
     'shell/plugins/notifications/Service.qml hunk 2')

edit('shell/plugins/notifications/Service.qml',
     '    persistenceSupported: true\n\n    onNotification: function(notification) { service.handleNotification(notification) }\n  }\n\n  // ------------------------------------------------------------- history replay\n',
     '    persistenceSupported: true\n\n    onNotification: function(notification) { service.handleNotification(notification) }\n  }\n\n  property var storageAlertKeys: Object.create(null)\n  property var pendingStorageAlerts: Object.create(null)\n  property int storageRestartCount: 0\n\n  function formatStorageBytes(bytes) {\n    var value = Math.max(0, Number(bytes) || 0)\n    var mib = Math.round(value / 1048576)\n    if (mib >= 1024)\n      return I18n.t("notifications.storageGiB").arg(I18n.formatNumber(value / 1073741824, 1))\n    return I18n.t("notifications.storageMiB").arg(I18n.formatNumber(mib, 0))\n  }\n\n  function dismissStorageAlert(mount) {\n    delete pendingStorageAlerts[mount]\n    var key = storageAlertKeys[mount]\n    delete storageAlertKeys[mount]\n    if (!key || !liveKeys[key]) return\n    liveKeys[key].row = null\n    closeToast(key, "dismissed")\n  }\n\n  function dismissAllStorageAlerts() {\n    var mounts = Object.keys(storageAlertKeys)\n    pendingStorageAlerts = Object.create(null)\n    for (var i = 0; i < mounts.length; i++)\n      dismissStorageAlert(mounts[i])\n  }\n\n  function flushPendingStorageAlerts() {\n    if (destroying) return\n    var mounts = Object.keys(pendingStorageAlerts)\n    for (var i = 0; i < mounts.length; i++) {\n      if (liveCount() >= maxLiveNotifications) return\n      var alert = pendingStorageAlerts[mounts[i]]\n      delete pendingStorageAlerts[mounts[i]]\n      if (alert) handleStorageAlert(alert)\n    }\n  }\n\n  function handleStorageAlert(alert) {\n    if (!alert || typeof alert.mount !== "string" || !alert.mount) return\n    if (alert.level === "") {\n      dismissStorageAlert(alert.mount)\n      return\n    }\n    if (alert.level !== "low" && alert.level !== "critical") return\n    var critical = alert.level === "critical"\n    var available = formatStorageBytes(alert.freeBytes)\n    var urgency = critical ? NotificationUrgency.Critical : NotificationUrgency.Normal\n    var existing = storageAlertKeys[alert.mount]\n    var key = (existing && liveKeys[existing]) ? existing : nextKey()\n    if (key !== existing) {\n      if (!reserveLive(key)) {\n        pendingStorageAlerts[alert.mount] = alert\n        return\n      }\n      storageAlertKeys[alert.mount] = key\n    }\n    delete pendingStorageAlerts[alert.mount]\n    var row = Store.normalise({\n      key: key,\n      app: "hexciri-action",\n      appIcon: "drive-harddisk",\n      summary: critical ? I18n.t("notifications.storageCritical") : I18n.t("notifications.storageLow"),\n      body: I18n.t("notifications.storageFree").arg(available).arg(alert.mount),\n      plainBody: true,\n      transient: true,\n      execArgv: JSON.stringify(["hexciri-launch-files", "--", "folio", alert.mount]),\n      urgency: urgency,\n      ts: Date.now() / 1000\n    })\n    row.groupKey = Markup.regroup(row)\n    row.duration = durationFor(urgency, 0)\n    deliver(key, row)\n  }\n\n  Timer {\n    id: storageRestartTimer\n    interval: 5000\n    repeat: false\n    onTriggered: if (!service.destroying) storageWatcher.running = true\n  }\n\n  Process {\n    id: storageWatcher\n    command: ["/usr/bin/python3", "-S", Quickshell.env("OMARCHY_PATH") + "/shell/plugins/notifications/storage.py"]\n    running: true\n    onExited: {\n      if (service.destroying) return\n      service.dismissAllStorageAlerts()\n      if (service.storageRestartCount >= 5) return\n      service.storageRestartCount += 1\n      storageRestartTimer.restart()\n    }\n    stdout: SplitParser {\n      onRead: function(line) {\n        var alert\n        try { alert = JSON.parse(line) } catch (e) { return }\n        service.storageRestartCount = 0\n        service.handleStorageAlert(alert)\n      }\n    }\n  }\n\n  // ------------------------------------------------------------- history replay\n',
     'shell/plugins/notifications/Service.qml hunk 3')

print("group D 187-update-sudo-reauth: %d edits applied" % changed)
