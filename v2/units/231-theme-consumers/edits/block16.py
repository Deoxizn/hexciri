#!/usr/bin/env python3
"""Unit 231 block16: Upstream #20926 — fix notifications placements binding loop.

Adapted to the fork's noteHeight(key, h) (upstream added width tracking
separately): defers non-arriving height updates to Qt.callLater so toast
size changes triggered while placements/leaving/expanded/sole notify never
re-enter snapshot()/layoutRevision synchronously, while preserving keyboard
dismissal jumps and revived leaving cards.
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#20926), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#20926)")


patch_file(
    "shell/plugins/notifications/Service.qml",
    [
        (
            """  // Fed target heights, never mid-animation ones, so layout moves on events.
  function noteHeight(key, h) {
    if (Math.abs((heights[key] || 0) - h) < 0.5) return
    // Measured while it is being inserted: the arrival's own move follows.
    if (key === arriving) {
      heights[key] = h
      return
    }
    if (fresh[key] && !expanded && !sceneRun.running) {
      heights[key] = h
      land()
    } else {
      commit(function() { service.heights[key] = h })
    }
    if (key === keyboardKey) keepSelectionInReach()
  }""",
            """  // Card heights can change while placements or its inputs (toasts, expanded,
  // sole, hovered) are notifying. Applying them synchronously reads placements
  // in snapshot() and bumps layoutRevision inside an active update (a binding
  // loop). Defer non-arriving updates to the next tick, preserving keyboard
  // dismissal jumps.
  property var pendingHeights: ({})
  property bool jumpedSinceMove: false

  function queueHeight(key, h) {
    if (key === arriving) {
      if (Math.abs((heights[key] || 0) - h) >= 0.5) heights[key] = h
      return
    }
    pendingHeights[key] = h
    Qt.callLater(flushHeights)
  }

  function flushHeights() {
    var queued = pendingHeights, instant = jumpedSinceMove
    pendingHeights = {}
    var entries = []
    for (var key in queued) {
      if (!liveKeys[key]) continue
      // A sender can revive a leaving card without changing its height again.
      if (leaving[key]) pendingHeights[key] = queued[key]
      else entries.push({ key: key, h: queued[key] })
    }
    applyHeights(entries, instant)
    jumpedSinceMove = false
  }

  function applyHeights(entries, instant) {
    var updates = [], allFresh = true, checkKeyboard = false
    for (var i = 0; i < entries.length; i++) {
      var e = entries[i], key = e.key
      if (Math.abs((heights[key] || 0) - e.h) < 0.5) continue
      updates.push({ key: key, h: e.h })
      if (!fresh[key]) allFresh = false
      if (key === keyboardKey) checkKeyboard = true
    }
    if (!updates.length) return
    if (instant || (!expanded && !sceneRun.running && allFresh)) {
      for (var j = 0; j < updates.length; j++) heights[updates[j].key] = updates[j].h
      land()
    } else {
      commit(function() {
        for (var k = 0; k < updates.length; k++) service.heights[updates[k].key] = updates[k].h
      })
    }
    if (checkKeyboard) keepSelectionInReach()
  }""",
        ),
        (
            """    sceneDuration = duration || arriveDuration
    layoutRevision += 1""",
            """    sceneDuration = duration || arriveDuration
    jumpedSinceMove = false
    layoutRevision += 1""",
        ),
        (
            """  function land() {
    sceneRun.stop()
    jumping = true""",
            """  function land() {
    sceneRun.stop()
    jumpedSinceMove = true
    jumping = true""",
        ),
        (
            """  // A move started after the jump settles on its own finish instead.
  function landed() { if (t >= 1) settled() }""",
            """  // A move started after the jump settles on its own finish instead. Queued
  // heights flush here too so a jump with no pending heights clears the flag.
  function landed() {
    flushHeights()
    if (t >= 1) settled()
  }""",
        ),
        (
            """        // A sender replacing a card on its way out gives it a fresh life:
        // it comes back, rather than leaving with the new words on it.
        if (service.leaving[key]) service.unmarkLeaving(key)""",
            """        // A sender replacing a card on its way out gives it a fresh life:
        // it comes back, rather than leaving with the new words on it.
        if (service.leaving[key]) {
          service.unmarkLeaving(key)
          if (service.pendingHeights[key] !== undefined) Qt.callLater(service.flushHeights)
        }""",
        ),
        (
            """        var landing = service.layout.placements[key]""",
            """        var landing = service.layoutWith(service.expanded, service.openDeck).placements[key]""",
        ),
        (
            """  function finishClose(key, reason) {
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
    delete heights[key]""",
            """  function finishClose(key, reason) {
    var at = rowIndexFor(key)
    delete pendingHeights[key]
    var reservation = liveKeys[key]
    if (!reservation) { unmarkLeaving(key); return }
    // Remove the row before unmarking leaving so layout never briefly sees
    // the closing card as live and front again.
    if (at >= 0) toasts.remove(at)
    unmarkLeaving(key)
    var archived = replaySender(key)
    releaseLive(key)
    if (archived) {
      if (reason === "expired") pruneHistoryRefs()
      else release(archived.entry.key, reason, true)
    }
    if (key.indexOf("placeholder") !== 0) storeClose(key, reason)
    release(key, reason)
    delete heights[key]""",
        ),
        (
            """              onTargetHeightChanged: if (surface.showingNotifications) service.noteHeight(model.key, targetHeight)
              Component.onCompleted: if (surface.showingNotifications) service.noteHeight(model.key, targetHeight)""",
            """              onTargetHeightChanged: if (surface.showingNotifications) service.queueHeight(model.key, targetHeight)
              Component.onCompleted: if (surface.showingNotifications) service.queueHeight(model.key, targetHeight)""",
        ),
    ],
    "function queueHeight(",
)
