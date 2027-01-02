#!/usr/bin/env python3
"""Unit 22 block05: Upstream #26355 — Dvorak DV label and ignore Yubico devices."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

edits = [
  ('shell/plugins/bar/widgets/KeyboardLayoutModel.js', '// The widget sits between fixed neighbours on the bar and has no room to grow.\nfunction shortLabel(description, briefs) {\n  if (!description) return ""\n\n  // A description like "constructor" reaches an inherited member rather than a\n  // brief, so take the lookup only when it hands back the string it promises.\n', '// The widget sits between fixed neighbours on the bar and has no room to grow.\nfunction shortLabel(description, briefs) {\n  if (!description) return ""\n  if (/dvorak/i.test(description)) return "DV"\n\n  // A description like "constructor" reaches an inherited member rather than a\n  // brief, so take the lookup only when it hands back the string it promises.\n'),
  ('shell/plugins/bar/widgets/KeyboardLayoutModel.js', '//\n// Missing a name here costs the accuracy the seat had before, never a keyboard:\n// anything unrecognised stays in the list.\nvar UNTYPED_KEYBOARDS = /^(hl-virtual-keyboard|power-button|sleep-button|lid-switch|video-bus)|(-wmi-hotkeys|-wireless-radio-control)(-\\d+)?$/\n\nfunction isTypedKeyboard(name) {\n  return !UNTYPED_KEYBOARDS.test(String(name || ""))\n', '//\n// Missing a name here costs the accuracy the seat had before, never a keyboard:\n// anything unrecognised stays in the list.\nvar UNTYPED_KEYBOARDS = /^(hl-virtual-keyboard|power-button|sleep-button|lid-switch|video-bus|yubico-)|(-wmi-hotkeys|-wireless-radio-control)(-\\d+)?$/\n\nfunction isTypedKeyboard(name) {\n  return !UNTYPED_KEYBOARDS.test(String(name || ""))\n'),
]

changed = 0
for rel, old, new in edits:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if old not in raw and new in raw:
        continue
    if raw.count(old) != 1:
        raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}")
    p.write_text(raw.replace(old, new, 1), encoding="utf-8")
    changed += 1
    print(f"patched: {rel}")

if changed:
    print(f"{Path(__file__).name}: {changed} edit(s) applied")
else:
    print(f"{Path(__file__).name}: already present, skipping")
