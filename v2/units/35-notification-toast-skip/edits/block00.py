import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # IPC invokeAction(): newestLive() instead of toasts.get(0).
    ("shell/plugins/notifications/Service.qml",
     "    function invokeAction(n: int): string {\n"
     "      if (toasts.count === 0) return \"none\"\n"
     "      return service.runDeed(String(toasts.get(0).key), n - 1) ? \"ok\" : \"none\"\n"
     "    }",
     "    function invokeAction(n: int): string {\n"
     "      var key = service.newestLive()\n"
     "      if (!key) return \"none\"\n"
     "      return service.runDeed(key, n - 1) ? \"ok\" : \"none\"\n"
     "    }",
     "Service.qml invokeAction(): act on newestLive(), skip a leaving toast"),
    # Upstream #22866 (2026-12-11): keep the sender's default action for the
    # replayable history rows when toast expiry or quiet mode hid them. Bounded
    # to replayCount (6) rows, which matters on low-memory machines.
    ("shell/plugins/notifications/Service.qml",
     r'''  property var refs: ({})
  property int refsRevision: 0''',
     r'''  property var refs: ({})
  property var historyRefs: Object.create(null)
  property int refsRevision: 0''',
     "Service.qml historyRefs map"),
    ("shell/plugins/notifications/Service.qml",
     r'''    for (var key in liveKeys)
      if (liveKeys[key].originalId === id && refs[key]) return key
    return ""''',
     r'''    for (var key in liveKeys)
      if (liveKeys[key].originalId === id && refs[key]) return key
    for (var archivedKey in historyRefs)
      if (historyRefs[archivedKey].ref.id === id) return archivedKey
    return ""''',
     "Service.qml keyForOriginal sees archived senders"),
    ("shell/plugins/notifications/Service.qml",
     r'''    var previous = refs[key]
    refs[key] = notification''',
     r'''    var archived = historyRefs[key]
    var previous = refs[key] || (archived && archived.ref)
    delete historyRefs[key]
    refs[key] = notification''',
     "Service.qml a replacement reuses the archived sender"),
    ("shell/plugins/notifications/Service.qml",
     r'''  function watchNotification(notification, key) {
    var reservation = liveKeys[key]
    notification.closed.connect(function() {
      if (service.refs[key] !== notification) return''',
     r'''  function watchNotification(notification, key) {
    notification.closed.connect(function() {
      var archived = service.historyRefs[key]
      if (archived && archived.ref === notification) {
        delete service.historyRefs[key]
        service.refsRevision += 1
      }
      if (service.refs[key] !== notification) return''',
     "Service.qml watchNotification drops the archived sender on close"),
    ("shell/plugins/notifications/Service.qml",
     r'''    var queued = false
    var refresh = function() {
      if (!queued) return
      queued = false
      if (reservation.refresh === refresh) reservation.refresh = null
      if (service.liveKeys[key] !== reservation || service.refs[key] !== notification) return
      service.handleNotification(notification)
    }
    var schedule = function() {
      if (queued || service.liveKeys[key] !== reservation || service.refs[key] !== notification) return
      queued = true
      reservation.refresh = refresh
      Qt.callLater(refresh)
    }''',
     r'''    var queued = false
    var reservation = null
    var refresh = function() {
      if (!queued) return
      queued = false
      if (reservation && reservation.refresh === refresh) reservation.refresh = null
      var archived = service.historyRefs[key]
      if (service.refs[key] === notification || (archived && archived.ref === notification))
        service.handleNotification(notification)
    }
    var schedule = function() {
      if (queued) return
      var archived = service.historyRefs[key]
      if (service.refs[key] === notification) {
        reservation = service.liveKeys[key]
        if (reservation) reservation.refresh = refresh
      } else if (archived && archived.ref === notification) {
        archived.updating = true
      } else {
        return
      }
      queued = true
      Qt.callLater(refresh)
    }''',
     "Service.qml updates reach an archived sender"),
    ("shell/plugins/notifications/Service.qml",
     r'''  function release(key, reason) {
    var ref = refs[key]
    if (!ref) return
    // Clear identity before invoking the QObject: its close signal can run
    // synchronously and must not cancel a row or release a newer sender.
    delete refs[key]''',
     r'''  function release(key, reason, fromHistory) {
    var archived = fromHistory && historyRefs[key]
    var ref = fromHistory ? archived && archived.ref : refs[key]
    if (!ref) return
    // Clear identity before invoking the QObject: its close signal can run
    // synchronously and must not cancel a row or release a newer sender.
    if (fromHistory) delete historyRefs[key]
    else delete refs[key]''',
     "Service.qml release can let go of an archived sender"),
    ("shell/plugins/notifications/Service.qml",
     r'''  function finishClose(key, reason) {
    unmarkLeaving(key)
    var at = rowIndexFor(key)
    if (!liveKeys[key]) return
    releaseLive(key)
    release(key, reason)
    if (at >= 0) toasts.remove(at)
    delete heights[key]
    delete fresh[key]
    // A placeholder (the empty-history notice) was never recorded.
    if (key.indexOf("placeholder") !== 0) storeClose(key, reason)
    layoutRevision += 1
  }''',
     r'''  function finishClose(key, reason) {
    unmarkLeaving(key)
    var at = rowIndexFor(key)
    var reservation = liveKeys[key]
    if (!reservation) return
    var archived = replaySender(key)
    releaseLive(key)
    if (archived) {
      if (reason === "expired") pruneHistoryRefs()
      else release(archived.entry.key, reason, true)
    }
    if (key.indexOf("placeholder") !== 0) storeClose(key, reason)
    release(key, reason)
    if (at >= 0) toasts.remove(at)
    delete heights[key]
    delete fresh[key]
    layoutRevision += 1
  }''',
     "Service.qml finishClose keeps the archived default action"),
    ("shell/plugins/notifications/Service.qml",
     r'''    var ref = refs[key]
    var actions = (ref && ref.actions) || []
    for (var i = 0; i < Math.min(actions.length, Security.MAX_ACTIONS); i++)
      if (String(actions[i].identifier) === "default") return true
    return !!(windowForPid(row.senderPid) || Markup.hostname(row.source) || String(row.link || ""))''',
     r'''    var archived = replaySender(key)
    if (senderAction(refs[key] || (archived && archived.ref), "default")) return true
    return !!(windowForPid(row.senderPid) || Markup.hostname(row.source) || String(row.link || ""))''',
     "Service.qml clickable counts an archived default action"),
    ("shell/plugins/notifications/Service.qml",
     r'''  // What the sender said can be done with this notification. A restored row
  // has no live sender, so it has none of these.
  function actionsOf(key, revision) { return senderActions(refs[key]) }''',
     r'''  // Replay only retains the sender's default action, which belongs to the card click.
  function actionsOf(key, revision) { return senderActions(refs[key]) }''',
     "Service.qml actionsOf comment"),
    ("shell/plugins/notifications/Service.qml",
     r'''  function invokeSenderAction(key, identifier) {
    var ref = refs[key]
    if (!ref || !ref.actions) return false
    for (var i = 0; i < Math.min(ref.actions.length, Security.MAX_ACTIONS); i++) {
      if (String(ref.actions[i].identifier) === identifier) {
        try { ref.actions[i].invoke(); return true } catch (e) { return false }
      }
    }
    return false
  }''',
     r'''  function invokeSenderAction(key, identifier) {
    var ref = refs[key]
    if (!ref && identifier === "default") {
      var archived = replaySender(key)
      ref = archived && archived.ref
    }
    var action = senderAction(ref, identifier)
    if (!action) return false
    try { action.invoke(); return true } catch (e) { return false }
  }

  function senderAction(ref, identifier) {
    var actions = (ref && ref.actions) || []
    for (var i = 0; i < Math.min(actions.length, Security.MAX_ACTIONS); i++)
      if (String(actions[i].identifier) === identifier) return actions[i]
    return null
  }''',
     "Service.qml invokeSenderAction uses senderAction"),
    ("shell/plugins/notifications/Service.qml",
     r'''  function storeRecord(row, reason) {
    var now = Date.now() / 1000
    historyEntries = Store.addHistory(historyEntries, Store.closedEntry(row, reason, now), now)
    saveSoon("history")
  }''',
     r'''  function storeRecord(row, reason) {
    var now = Date.now() / 1000
    var entry = Store.closedEntry(row, reason, now)
    historyEntries = Store.addHistory(historyEntries, entry, now)
    var ref = refs[row.key]
    // Toast lifetime is separate from the default action while history keeps the row.
    if (historyEntries[0] === entry && !row.expireTimeout && !Delivery.isEphemeral(row) &&
        (reason === "expired" || reason === "silenced" || reason === "fullscreen") && senderAction(ref, "default")) {
      historyRefs[row.key] = { ref: ref, entry: entry, updating: false }
      delete refs[row.key]
      refsRevision += 1
    }
    pruneHistoryRefs()
    saveSoon("history")
  }

  function pruneHistoryRefs() {
    var kept = Object.create(null)
    for (var i = 0; i < Math.min(historyEntries.length, replayCount); i++)
      kept[historyEntries[i].key] = historyEntries[i]
    for (var liveKey in liveKeys) {
      var archived = liveKeys[liveKey].historyRef
      if (archived && historyRefs[archived.entry.key] === archived) kept[archived.entry.key] = archived.entry
    }
    for (var key in historyRefs)
      if (kept[key] !== historyRefs[key].entry) release(key, "expired", true)
  }

  function replaySender(key) {
    var archived = liveKeys[key] && liveKeys[key].historyRef
    return archived && !archived.updating && historyRefs[archived.entry.key] === archived ? archived : null
  }''',
     "Service.qml storeRecord archives the default action, bounded by replayCount"),
    ("shell/plugins/notifications/Service.qml",
     r'''    if (kept.length !== historyEntries.length) {
      historyEntries = kept
      saveSoon("history")
    }''',
     r'''    if (kept.length !== historyEntries.length) {
      historyEntries = kept
      pruneHistoryRefs()
      saveSoon("history")
    }''',
     "Service.qml currentHistory prunes archived senders"),
    ("shell/plugins/notifications/Service.qml",
     r'''    historyEntries = Store.retain(historyEntries.concat(Store.parseHistory(text)), Date.now() / 1000)
    historyLoaded = true''',
     r'''    historyEntries = Store.retain(historyEntries.concat(Store.parseHistory(text)), Date.now() / 1000)
    pruneHistoryRefs()
    historyLoaded = true''',
     "Service.qml loadHistory prunes archived senders"),
    ("shell/plugins/notifications/Service.qml",
     r'''      if (!reserveLive(row.key)) break
      showRow(row)''',
     r'''      if (!reserveLive(row.key)) break
      var archived = historyRefs[rows[i].key]
      if (replay && archived && archived.entry === rows[i]) liveKeys[row.key].historyRef = archived
      showRow(row)''',
     "Service.qml restoreRows ties a replay to its archived sender"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("notification-toast-skip patch: %d file edits applied" % len(changed))
