#!/usr/bin/env python3
"""Unit 231 block21: Upstream #26077 — avoid crashing btop on theme/transparency changes.

Drops hexciri-restart-btop from bin/hexciri-hyprland-window-transparency and
updates hexciri-restart-btop summary text (Go cmd/omarchy-theme half skipped).
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

p1 = fork / "bin/hexciri-hyprland-window-transparency"
r1 = p1.read_text(encoding="utf-8")
if "hexciri-theme-set-foot || true" in r1:
    print("bin/hexciri-hyprland-window-transparency: already patched (#26077), skipping")
else:
    old1 = "hexciri-theme-set-foot\nhexciri-restart-btop"
    new1 = "hexciri-theme-set-foot || true"
    if r1.count(old1) != 1:
        raise SystemExit(f"bin/hexciri-hyprland-window-transparency: expected 1 match, got {r1.count(old1)}")
    p1.write_text(r1.replace(old1, new1, 1), encoding="utf-8")
    print("patched: bin/hexciri-hyprland-window-transparency (#26077)")

p2 = fork / "bin/hexciri-restart-btop"
r2 = p2.read_text(encoding="utf-8")
if "can crash btop after toggling panels" in r2:
    print("bin/hexciri-restart-btop: already patched (#26077), skipping")
else:
    old2 = "# omarchy:summary=Reload btop configuration (used by the Hexciri theme switching)."
    new2 = "# omarchy:summary=Reload btop configuration manually (can crash btop after toggling panels)"
    if r2.count(old2) != 1:
        raise SystemExit(f"bin/hexciri-restart-btop: expected 1 match, got {r2.count(old2)}")
    p2.write_text(r2.replace(old2, new2, 1), encoding="utf-8")
    print("patched: bin/hexciri-restart-btop (#26077)")
