#!/usr/bin/env python3
"""Unit 96 block01: Upstream #26026 — resync every WallClock on wake, timezone change, and unlock."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

clock_sync = fork / "shell/Commons/ClockSync.qml"
cs_content = """pragma Singleton
import QtQuick

// Broadcasts a system clock jump, timezone change, or session unlock to every
// live WallClock so each one catches up without every plugin wiring its own IPC.
QtObject {
  signal resyncRequested()

  function resync() {
    resyncRequested()
  }
}
"""
if not clock_sync.exists() or clock_sync.read_text(encoding="utf-8") != cs_content:
    clock_sync.write_text(cs_content, encoding="utf-8")
    print("patched: shell/Commons/ClockSync.qml (#26026)")
else:
    print("shell/Commons/ClockSync.qml: already patched (#26026), skipping")


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26026), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#26026)")


patch_file(
    "shell/Commons/WallClock.qml",
    [
        (
            "  onStepChanged: arm()\n",
            "  readonly property Connections _sync: Connections {\n"
            "    target: ClockSync\n"
            "    function onResyncRequested() { root.resync() }\n"
            "  }\n\n"
            "  onStepChanged: arm()\n",
        ),
    ],
    "target: ClockSync",
)

patch_file(
    "shell/Commons/qmldir",
    [
        (
            "WallClock 1.0 WallClock.qml\n",
            "WallClock 1.0 WallClock.qml\nsingleton ClockSync 1.0 ClockSync.qml\n",
        ),
    ],
    "singleton ClockSync 1.0 ClockSync.qml",
)

patch_file(
    "shell/plugins/lock/Service.qml",
    [
        (
            "    function resync(): string {\n"
            "      root.clockResyncs++\n"
            "      if (clockLoader.item) clockLoader.item.resync()\n"
            '      return "ok"\n'
            "    }\n",
            "    function resync(): string {\n"
            "      root.clockResyncs++\n"
            "      ClockSync.resync()\n"
            '      return "ok"\n'
            "    }\n",
        ),
    ],
    "ClockSync.resync()",
)

patch_file(
    "shell/plugins/panels/clock/BarWidget.qml",
    [
        (
            '    function refresh(): void { root.broadcast("refresh") }\n'
            '    function resync(): void { root.broadcast("resync") }\n',
            "    function refresh(): void {\n"
            "      ClockSync.resync()\n"
            '      root.broadcast("refresh")\n'
            "    }\n"
            "    function resync(): void {\n"
            "      ClockSync.resync()\n"
            '      root.broadcast("resync")\n'
            "    }\n",
        ),
    ],
    "ClockSync.resync()",
)

patch_file(
    "shell/shell.qml",
    [
        (
            "  onSessionLockedChanged: Commons.OsdState.setSessionLocked(sessionLocked)\n",
            "  onSessionLockedChanged: {\n"
            "    Commons.OsdState.setSessionLocked(sessionLocked)\n"
            "    if (!sessionLocked) Commons.ClockSync.resync()\n"
            "  }\n",
        ),
    ],
    "ClockSync.resync()",
)
