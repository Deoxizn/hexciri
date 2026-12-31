#!/usr/bin/env python3
"""Unit 151 block12: Upstream #24142 — ignore wall-clock jumps in battery usage history.

Preserves startLevel added by block10 (#26067).
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#24142), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#24142)")


patch_file(
    "shell/plugins/services/battery/BatteryModel.js",
    [
        (
            "// `held` is what has been true since the last record and `now` what is true at\n"
            "// this one: { at, plugged, screenOn, level }, at in epoch seconds.\n"
            "// Records further apart than maxGap span a suspend: the screen was off for\n"
            "// it, and it was on external power only if it was at both ends.\n"
            "function recordUsage(hours, held, now, maxGap) {\n"
            "  var current = now.at - now.at % 3600\n"
            "  var oldest = current - 23 * 3600\n"
            "  var next = {}\n"
            "  for (var key in hours) if (Number(key) >= oldest && Number(key) <= current) next[key] = hours[key]\n\n"
            "  var slept = held && now.at - held.at > maxGap\n"
            "  var plugged = held && held.plugged && (!slept || now.plugged)\n"
            "  var screenOn = held && held.screenOn && !slept\n"
            "  if (plugged || screenOn) {\n"
            "    var end\n"
            "    for (var t = Math.max(held.at, oldest); t < now.at; t = end) {\n"
            "      var start = t - t % 3600\n"
            "      end = Math.min(start + 3600, now.at)\n"
            "      var hour = next[start] || { screen: 0, plugged: 0 }\n"
            "      next[start] = {\n"
            "        screen: hour.screen + (screenOn ? end - t : 0),\n"
            "        plugged: hour.plugged + (plugged ? end - t : 0),\n"
            "        used: hour.used,\n"
            "        startLevel: hour.startLevel,\n"
            "        level: hour.level\n"
            "      }\n"
            "    }\n"
            "  }\n\n"
            "  var last = next[current] || { screen: 0, plugged: 0 }\n"
            "  next[current] = {\n"
            "    screen: last.screen,\n"
            "    plugged: last.plugged,\n"
            "    // A drop since a record older than the window is mostly older drain.\n"
            "    used: (last.used || 0) + (held && held.at >= oldest ? Math.max(0, held.level - now.level) : 0),\n"
            "    startLevel: last.startLevel ?? last.level ?? now.level,\n"
            "    level: now.level\n"
            "  }\n"
            "  return next\n"
            "}\n\n"
            "// Persist whenever the battery level moves by at least 1 percentage point,\n"
            "// the hour rolls over, or 5 minutes pass so a Wayland disconnect on shutdown\n"
            "// cannot drop up to an hour of charging or usage (without jitter-writing at\n"
            "// x.5% rounding boundaries).\n"
            "function shouldSaveUsage(savedAt, savedLevel, now, force) {\n"
            "  if (force || !savedAt) return true\n"
            "  if (Math.floor(now.at / 3600) !== Math.floor(savedAt / 3600)) return true\n"
            "  if (Math.abs(now.level - savedLevel) >= 1) return true\n"
            "  return now.at - savedAt >= 300\n"
            "}\n",
            "// Seconds since boot (CLOCK_BOOTTIME): advances through suspend, ignores clock steps.\n"
            "function parseUptime(text) {\n"
            "  var seconds = parseFloat(text)\n"
            "  return isFinite(seconds) && seconds >= 0 ? Math.floor(seconds) : -1\n"
            "}\n\n"
            "// `held` is what has been true since the last record and `now` what is true at\n"
            "// this one: { at, boot, plugged, screenOn, level }, with `at` in epoch seconds\n"
            "// and optional `boot` in CLOCK_BOOTTIME seconds from /proc/uptime.\n"
            "// Records further apart than maxGap span a suspend: the screen was off for\n"
            "// it, and it was on external power only if it was at both ends. When wall time\n"
            "// diverges from CLOCK_BOOTTIME by more than maxGap, the system clock jumped\n"
            "// (e.g. NTP sync after a stale RTC on first boot), so drop pre-jump buckets\n"
            "// and credit only the real elapsed boot time.\n"
            "function recordUsage(hours, held, now, maxGap, saved, force) {\n"
            "  var current = now.at - now.at % 3600\n"
            "  var oldest = current - 23 * 3600\n"
            '  var hasBoot = !!(held && typeof held.boot === "number" && held.boot >= 0 && typeof now.boot === "number" && now.boot >= 0)\n'
            "  var wallDelta = held ? now.at - held.at : 0\n"
            "  var elapsed = hasBoot ? Math.max(0, now.boot - held.boot) : wallDelta\n"
            "  var jumped = hasBoot && Math.abs(wallDelta - elapsed) > maxGap\n\n"
            "  var next = {}\n"
            "  if (!jumped) {\n"
            "    for (var key in hours) if (Number(key) >= oldest && Number(key) <= current) next[key] = hours[key]\n"
            "  }\n\n"
            "  var slept = held && elapsed > maxGap\n"
            "  var plugged = held && held.plugged && (!slept || now.plugged)\n"
            "  var screenOn = held && held.screenOn && !slept\n"
            "  var since = now.at - elapsed\n"
            "  if (held && elapsed > 0 && (plugged || screenOn)) {\n"
            "    var end\n"
            "    for (var t = Math.max(since, oldest); t < now.at; t = end) {\n"
            "      var start = t - t % 3600\n"
            "      end = Math.min(start + 3600, now.at)\n"
            "      var hour = next[start] || { screen: 0, plugged: 0 }\n"
            "      next[start] = {\n"
            "        screen: Math.min(3600, hour.screen + (screenOn ? end - t : 0)),\n"
            "        plugged: Math.min(3600, hour.plugged + (plugged ? end - t : 0)),\n"
            "        used: hour.used,\n"
            "        startLevel: hour.startLevel,\n"
            "        level: hour.level\n"
            "      }\n"
            "    }\n"
            "  }\n\n"
            "  var last = next[current] || { screen: 0, plugged: 0 }\n"
            "  next[current] = {\n"
            "    screen: last.screen,\n"
            "    plugged: last.plugged,\n"
            "    // A drop since a record older than the window is mostly older drain.\n"
            "    used: (last.used || 0) + (held && since >= oldest ? Math.max(0, held.level - now.level) : 0),\n"
            "    startLevel: last.startLevel ?? last.level ?? now.level,\n"
            "    level: now.level\n"
            "  }\n"
            "  return { history: next, persist: shouldSaveUsage(saved, now, force || jumped) }\n"
            "}\n\n"
            "// Persist whenever the battery level moves by at least 1 percentage point,\n"
            "// the hour rolls over, the clock steps backward, or 5 minutes pass so a Wayland\n"
            "// disconnect on shutdown cannot drop up to an hour of charging or usage\n"
            "// (without jitter-writing at x.5% rounding boundaries).\n"
            "function shouldSaveUsage(saved, now, force) {\n"
            "  if (force || !saved) return true\n"
            "  if (now.at < saved.at) return true\n"
            "  if (Math.floor(now.at / 3600) !== Math.floor(saved.at / 3600)) return true\n"
            "  if (Math.abs(now.level - saved.level) >= 1) return true\n"
            "  return now.at - saved.at >= 300\n"
            "}\n",
        ),
        (
            "    parseUsage: parseUsage,\n",
            "    parseUsage: parseUsage,\n    parseUptime: parseUptime,\n",
        ),
    ],
    "function parseUptime(",
)

patch_file(
    "shell/plugins/services/battery/Service.qml",
    [
        (
            "  property real usageSavedAt: 0\n"
            "  property real usageSavedLevel: -1\n",
            "  property var usageSaved: null\n",
        ),
        (
            "  function recordUsage(save) {\n"
            "    if (batteryPercentage() < 0) return\n"
            "    var level = Math.round(power.displayDevice.percentage * 1000) / 10\n"
            "    if (!usageHeld) usage = BatteryModel.parseUsage(usageFile.text())\n\n"
            "    var now = { at: Math.floor(Date.now() / 1000), plugged: !power.onBattery, screenOn: screenOn, level: level }\n"
            "    var persist = BatteryModel.shouldSaveUsage(usageSavedAt, usageSavedLevel, now, save)\n"
            "    usage = BatteryModel.recordUsage(usage, usageHeld, now, 90)\n"
            "    usageHeld = now\n"
            "    if (persist) {\n"
            "      usageSavedAt = now.at\n"
            "      usageSavedLevel = now.level\n"
            '      usageFile.setText(JSON.stringify(usage) + "\\n")\n'
            "    }\n"
            "  }\n",
            "  FileView {\n"
            "    id: uptimeFile\n"
            '    path: "/proc/uptime"\n'
            "    printErrors: false\n"
            "    preload: false\n"
            "    blockAllReads: true\n"
            "  }\n\n"
            "  function recordUsage(save) {\n"
            "    if (batteryPercentage() < 0) return\n"
            "    var level = Math.round(power.displayDevice.percentage * 1000) / 10\n"
            "    if (!usageHeld) usage = BatteryModel.parseUsage(usageFile.text())\n\n"
            "    uptimeFile.reload()\n"
            "    var now = { at: Math.floor(Date.now() / 1000), boot: BatteryModel.parseUptime(uptimeFile.text()), plugged: !power.onBattery, screenOn: screenOn, level: level }\n"
            "    var record = BatteryModel.recordUsage(usage, usageHeld, now, 90, usageSaved, save)\n"
            "    usage = record.history\n"
            "    usageHeld = now\n"
            "    if (record.persist) {\n"
            "      usageSaved = now\n"
            '      usageFile.setText(JSON.stringify(usage) + "\\n")\n'
            "    }\n"
            "  }\n",
        ),
    ],
    "id: uptimeFile",
)
