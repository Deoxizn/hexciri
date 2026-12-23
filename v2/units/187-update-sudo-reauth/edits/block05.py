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
     '        service.arriving = key\n        toasts.insert(0, row)\n        service.arriving = ""\n        // It drops in from just above where it lands, from under the bar for\n        // the top card, and fades in on the way.\n        var landing = service.layout.placements[key]\n',
     '        service.arriving = key\n        toasts.insert(0, row)\n        service.arriving = ""\n        if (!pending.heard) service.announce(row)\n        // It drops in from just above where it lands, from under the bar for\n        // the top card, and fades in on the way.\n        var landing = service.layout.placements[key]\n',
     'shell/plugins/notifications/Service.qml hunk 1')

edit('shell/plugins/notifications/Service.qml',
     "        service.retarget(snap, deckNow, service.arriveDuration)\n      }\n    })\n  }\n\n  // Let go of the sender's object. Untracking tells it the notification\n",
     '        service.retarget(snap, deckNow, service.arriveDuration)\n      }\n    })\n  }\n\n  // Cards take no focus, so a screen reader is told about a new one, by the\n  // display showing the deck. Orca drops an announcement within 100ms of the\n  // last, so cards arriving together are read as one.\n  property var unspoken: []\n  signal announced(string text)\n  function announce(row) {\n    unspoken.push(Store.redacted(row) ? I18n.t("notifications.redactedSummary") : Delivery.spoken(row))\n    if (!speakSoon.running) speakSoon.start()\n  }\n  function speakNow(unlocked) {\n    var text = unspoken.filter(function(words) { return !!words }).join(". ")\n    unspoken = []\n    if (text && unlocked && !(shell && shell.sessionLocked)) announced(text)\n  }\n  Timer { id: speakSoon; interval: 250; onTriggered: lockProbe.connected = true }\n\n  // A lock hides the cards, so nothing is read over one. The compositor is\n  // asked, as another locker may hold it, or this shell have restarted under it.\n  Socket {\n    id: lockProbe\n    path: Hyprland.requestSocketPath\n    onConnectedChanged: if (connected) { write("locked"); flush() }\n    onError: service.speakNow(false)\n    parser: SplitParser {\n      splitMarker: ""\n      onRead: function(reply) {\n        lockProbe.connected = false\n        service.speakNow(reply.trim() === "false")\n      }\n    }\n  }\n\n  // Let go of the sender\'s object. Untracking tells it the notification\n',
     'shell/plugins/notifications/Service.qml hunk 2')

edit('shell/plugins/notifications/Service.qml',
     '        width: service.notificationWidth + motionInset + surface.margins.right\n        height: deck.y + deck.height + motionInset\n        clip: true\n\n        Item {\n          id: deck\n',
     '        width: service.notificationWidth + motionInset + surface.margins.right\n        height: deck.y + deck.height + motionInset\n        clip: true\n\n        Connections {\n          target: service\n          function onAnnounced(text) {\n            if (surface.showingNotifications) clipper.Accessible.announce(text, Accessible.Polite)\n          }\n        }\n\n        Item {\n          id: deck\n',
     'shell/plugins/notifications/Service.qml hunk 3')

print("Group C 187-update-sudo-reauth: %d edits applied" % changed)
