#!/usr/bin/env python3
"""Unit 231 block13: Upstream #26031 (tagged replacement notifications) + #26056 (withdrawn out of history).

Adapted cleanly onto Hexciri's existing historyRefs + CloseRequested architecture.
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26031/#26056), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#26031/#26056)")


patch_file(
    "shell/plugins/notifications/Store.js",
    [
        (
            '    sticky: hints["hexciri-sticky"] === true || hints["hexciri-sticky"] === 1,\n',
            '    sticky: hints["hexciri-sticky"] === true || hints["hexciri-sticky"] === 1,\n'
            "    replaceTag: replaceTagOf(hints),\n"
            '    replaceScope: replaceScopeOf({ app: raw.app, source: id.source, senderPid: Number(hints["sender-pid"] || 0) || 0 },\n'
            '                                 n.desktopEntry || hints["desktop-entry"]),\n',
        ),
        (
            "// The fields an in-place update (replaces_id) must write through to the row.\n"
            'var ROLES = ["originalId", "senderPid", "execArgv", "execActions", "glyph", "transient", "sticky", "app", "appIcon", "summary", "body", "rawBody", "bodyRich",\n',
            "// Legacy mako/dunst replacement hints: senders that don't track replaces_id\n"
            "// reuse a string tag so progress or status updates overwrite one card.\n"
            "var MAX_REPLACE_TAG = 256\n"
            'var REPLACE_HINTS = ["x-canonical-private-synchronous", "x-dunst-stack-tag"]\n\n'
            "function replaceTagOf(hints) {\n"
            '  if (!hints) return ""\n'
            "  for (var i = 0; i < REPLACE_HINTS.length; i++) {\n"
            "    var value = hints[REPLACE_HINTS[i]]\n"
            '    if (typeof value !== "string") continue\n'
            "    var trimmed = value.trim()\n"
            "    if (trimmed) return Security.bounded(trimmed, MAX_REPLACE_TAG)\n"
            "  }\n"
            '  return ""\n'
            "}\n\n"
            "// Scope legacy replacement hints to the same sender so unrelated apps or sites\n"
            '// sharing a generic tag ("volume", "progress") never overwrite one another.\n'
            "function replaceScopeOf(row, desktopEntry) {\n"
            '  if (!row) return ""\n'
            '  var app = String(row.app || "").trim()\n'
            '  var source = String(row.source || "").trim()\n'
            '  if (app || source) return JSON.stringify(["app", app, source])\n'
            "  var entry = Security.bounded(desktopEntry, 256).trim()\n"
            '  if (entry) return JSON.stringify(["desktop", entry])\n'
            "  var pid = Number(row.senderPid || 0) || 0\n"
            '  return pid > 0 ? JSON.stringify(["pid", pid]) : ""\n'
            "}\n\n"
            "function sameReplaceSlot(row, shown) {\n"
            "  if (!row || !shown) return false\n"
            "  if (!row.replaceTag || row.replaceTag !== shown.replaceTag) return false\n"
            "  return !!row.replaceScope && row.replaceScope === shown.replaceScope\n"
            "}\n\n"
            "// The fields an in-place update (replaces_id) must write through to the row.\n"
            'var ROLES = ["originalId", "senderPid", "execArgv", "execActions", "glyph", "transient", "sticky", "replaceTag", "replaceScope", "app", "appIcon", "summary", "body", "rawBody", "bodyRich",\n',
        ),
        (
            "function isDuplicate(row, shown) {\n"
            "  if (!row || !shown || Math.abs(row.ts - shown.ts) > DUPLICATE_WINDOW) return false\n",
            "function isDuplicate(row, shown) {\n"
            "  if (!row || !shown || Math.abs(row.ts - shown.ts) > DUPLICATE_WINDOW) return false\n"
            "  // Tagged cards already have a slot lookup. Matching text must not bypass it.\n"
            "  if (row.replaceTag || shown.replaceTag) return false\n",
        ),
        (
            '  key: "", originalId: 0, senderPid: 0, execArgv: "", execActions: "", glyph: "", transient: false, sticky: false, app: "", appIcon: "", summary: "", body: "",\n',
            '  key: "", originalId: 0, senderPid: 0, execArgv: "", execActions: "", glyph: "", transient: false, sticky: false, replaceTag: "", replaceScope: "", app: "", appIcon: "", summary: "", body: "",\n',
        ),
        (
            "  out.source = out.source.slice(0, Security.MAX_SOURCE)\n",
            "  out.source = out.source.slice(0, Security.MAX_SOURCE)\n"
            "  out.replaceTag = out.replaceTag.trim().slice(0, MAX_REPLACE_TAG)\n"
            '  out.replaceScope = out.replaceTag ? out.replaceScope.slice(0, 2048) : ""\n',
        ),
    ],
    "function sameReplaceSlot(",
)

patch_file(
    "shell/plugins/notifications/Service.qml",
    [
        (
            "  function keyForDuplicate(row, notification) {\n",
            "  // Legacy mako/dunst replacement hints (`x-canonical-private-synchronous`,\n"
            "  // `x-dunst-stack-tag`), scoped to the same sender. Leaving cards finish\n"
            "  // departing rather than being resurrected, and normal `replaces_id` wins\n"
            "  // ahead of this lookup.\n"
            "  function keyForReplaceTag(row) {\n"
            '    if (!row || !row.replaceTag || !row.replaceScope) return ""\n'
            "    for (var key in liveKeys) {\n"
            "      if (leaving[key]) continue\n"
            "      var at = rowIndexFor(key)\n"
            "      var shown = liveKeys[key].row || (at >= 0 ? toasts.get(at) : null)\n"
            "      if (Store.sameReplaceSlot(row, shown)) return key\n"
            "    }\n"
            '    return ""\n'
            "  }\n\n"
            "  function keyForDuplicate(row, notification) {\n",
        ),
        (
            "    var key = known || keyForDuplicate(row, notification) || nextKey()\n",
            "    var key = known || keyForReplaceTag(row) || keyForDuplicate(row, notification) || nextKey()\n",
        ),
        (
            "      if (reason === NotificationCloseReason.CloseRequested) {\n"
            "        var pending = service.liveKeys[key]\n"
            "        if (pending) pending.row = null // A queued showRow would otherwise revive the departing card.\n"
            '        service.closeToast(key, "closed", true)\n'
            "      } else if (service.rowIndexFor(key) < 0) service.finishClose(key, \"closed\")\n",
            "      if (reason === NotificationCloseReason.CloseRequested) {\n"
            "        var saved = Store.liveEntry(service.historyEntries, key)\n"
            "        if (saved && saved.originalId === notification.id) {\n"
            "          service.historyEntries = Store.dropLive(service.historyEntries, key)\n"
            '          service.saveSoon("history")\n'
            "        }\n"
            "        var pending = service.liveKeys[key]\n"
            "        if (pending) pending.row = null // A queued showRow would otherwise revive the departing card.\n"
            '        service.closeToast(key, "withdrawn", true)\n'
            "      } else if (service.rowIndexFor(key) < 0) service.finishClose(key, \"closed\")\n",
        ),
        (
            "    storeDrop(key)\n"
            "    storeRecord(entry, reason)\n",
            "    storeDrop(key)\n"
            '    if (reason !== "withdrawn") storeRecord(entry, reason)\n',
        ),
    ],
    "function keyForReplaceTag(",
)
