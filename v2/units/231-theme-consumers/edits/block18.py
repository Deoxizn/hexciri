#!/usr/bin/env python3
"""Unit 231 block18: Upstream #26210 — light up held-down menu row."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "shell/plugins/menu/Menu.qml"
raw = p.read_text(encoding="utf-8")
sentinel = "Style.pressedFillFor(root.foreground, Commons.Color.accent)"
if sentinel in raw:
    print("shell/plugins/menu/Menu.qml: already patched (#26210), skipping")
    raise SystemExit(0)

old = """              borderSpec: row.hasCursor ? root.selectedBorderSpec : Border.none()

              Rectangle {
                visible: false"""
new = """              borderSpec: row.hasCursor ? root.selectedBorderSpec : Border.none()

              // Held down, the row lights up, as a button does.
              Rectangle {
                anchors.fill: parent
                visible: mouseArea.pressed && !row.disabled
                radius: row.radius
                color: Style.pressedFillFor(root.foreground, Commons.Color.accent)
              }

              Rectangle {
                visible: false"""
if raw.count(old) != 1:
    raise SystemExit(f"shell/plugins/menu/Menu.qml: expected 1 match, got {raw.count(old)}")
p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: shell/plugins/menu/Menu.qml (#26210)")
