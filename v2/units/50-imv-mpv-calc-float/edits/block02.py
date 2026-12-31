#!/usr/bin/env python3
"""Unit 50 block02: Upstream #25919 — don't blur behind Logos Bible Study's menus."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
target = fork / "default/hypr/apps/logos.lua"
content = """-- Logos Bible Study under Wine. Its menus are untitled XWayland windows that
-- draw their own soft shadow, so blurring behind them frames each in a dark box.
-- popups_ignorealpha in glass.lua only covers native Wayland popups.
-- The main window has a title and keeps its blur.
o.window({ class = "^logos\\\\.exe$", title = "^$" }, { no_blur = true })
"""
if target.exists() and target.read_text(encoding="utf-8") == content:
    print("default/hypr/apps/logos.lua: already patched (#25919), skipping")
else:
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(content, encoding="utf-8")
    print("patched: default/hypr/apps/logos.lua (#25919)")
