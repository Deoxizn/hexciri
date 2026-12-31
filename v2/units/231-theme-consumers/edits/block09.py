#!/usr/bin/env python3
"""Unit 231 block09: Upstream #25989 (weather hero type scale) + #25960 (Ctrl+N/P in clipboard & menu)."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str, tag: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched ({tag}), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} ({tag})")


patch_file(
    "shell/plugins/panels/weather/Panel.qml",
    [
        (
            "            // Decorative condition emoji; intentionally larger than the\n"
            "            // Style.font.* scale's displayLarge (28).\n"
            "            font.pixelSize: 64\n",
            "            // Condition glyph follows the shell's type scale so it fits the\n"
            "            // popup at any text-size setting.\n"
            "            font.pixelSize: Style.font.displayLarge\n",
        ),
        (
            "              // Hero temperature read-out; deliberately oversized, outside\n"
            "              // the Style.font.* scale.\n"
            "              font.pixelSize: 56\n",
            "              // Hero temperature read-out, kept inside the shell's type scale.\n"
            "              font.pixelSize: Style.font.display\n",
        ),
        (
            "              anchors.top: tempBig.top\n"
            "              anchors.topMargin: Style.space(10)\n",
            "              anchors.baseline: tempBig.baseline\n",
        ),
    ],
    "font.pixelSize: Style.font.displayLarge",
    "#25989",
)

for rel in ("shell/plugins/clipboard/Clipboard.qml", "shell/plugins/menu/Menu.qml"):
    patch_file(
        rel,
        [
            (
                "          } else if (event.key === Qt.Key_Up) {\n"
                "            root.select(-1)\n"
                "            event.accepted = true\n"
                "          } else if (event.key === Qt.Key_Down) {\n",
                "          } else if (event.key === Qt.Key_Up || (event.key === Qt.Key_P && event.modifiers === Qt.ControlModifier)) {\n"
                "            root.select(-1)\n"
                "            event.accepted = true\n"
                "          } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_N && event.modifiers === Qt.ControlModifier)) {\n",
            ),
        ],
        "event.key === Qt.Key_P && event.modifiers === Qt.ControlModifier",
        "#25960",
    )
