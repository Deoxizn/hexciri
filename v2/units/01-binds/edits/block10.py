#!/usr/bin/env python3
"""Unit 01 block10: Upstream #26172 — capture focused monitor without a Print Screen key."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, old: str, new: str, sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26172), skipping")
        return
    if raw.count(old) != 1:
        raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}")
    p.write_text(raw.replace(old, new, 1), encoding="utf-8")
    print(f"patched: {rel} (#26172)")


patch_file(
    "default/hypr/bindings/utilities.lua",
    'o.bind("SUPER + CTRL + ALT + C", "Screenshot", "hexciri-capture-screenshot")',
    'o.bind("SUPER + CTRL + ALT + C", "Screenshot", "hexciri-capture-screenshot")\n'
    'o.bind("SUPER + SHIFT + CTRL + C", "Screenshot focused monitor", "hexciri-capture-screenshot fullscreen")',
    "Screenshot focused monitor",
)

patch_file(
    "default/i18n/en/keybindings.json",
    '  "Screenshot": "Screenshot",',
    '  "Screenshot": "Screenshot",\n  "Screenshot focused monitor": "Screenshot focused monitor",',
    "Screenshot focused monitor",
)
