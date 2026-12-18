import sys

root = sys.argv[1]
fp = root + "/shell/plugins/notifications/Service.qml"

# Upstream #23646: CloseNotification explicitly asks the shell to remove a
# card, even one that is already visible and has no timeout. A queued showRow
# must not revive it.
EDITS = [
    ("""    notification.closed.connect(function() {
      var archived = service.historyRefs[key]
""",
     """    notification.closed.connect(function(reason) {
      var archived = service.historyRefs[key]
"""),
    ("""      // Visible snapshots outlive their sender; pending rows must not appear
      // after the sender withdraws them.
      if (service.rowIndexFor(key) < 0) service.finishClose(key, "closed")
""",
     """      // A visible snapshot can outlive its sender, but CloseNotification
      // explicitly asks us to remove it, even if it has no timeout.
      if (reason === NotificationCloseReason.CloseRequested) {
        var pending = service.liveKeys[key]
        if (pending) pending.row = null // A queued showRow would otherwise revive the departing card.
        service.closeToast(key, "closed", true)
      } else if (service.rowIndexFor(key) < 0) service.finishClose(key, "closed")
"""),
]

with open(fp) as f:
    s = f.read()
changed = 0
for old, new in EDITS:
    if old not in s and new in s:
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): close notification" % (fp, s.count(old)), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
with open(fp, "w") as f:
    f.write(s)
print("close notification removal: %d edits applied" % changed)
