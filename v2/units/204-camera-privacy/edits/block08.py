#!/usr/bin/env python3
"""Unit 204 block08: Upstream #25969 — leave Acer Swift SF515-51T touchpad key to firmware."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "default/hypr/bindings/media.lua"
raw = p.read_text(encoding="utf-8")

sentinel = 'model ~= "Swift SF515-51T"'
if sentinel in raw:
    print("default/hypr/bindings/media.lua: already patched (#25969), skipping")
    sys.exit(0)

old = 'o.bind("XF86TouchpadOff", "Disable touchpad", "hexciri-device-touchpad off", { locked = true })\n'
new = (
    "\n-- This Swift toggles the touchpad in firmware and reports Off in both directions.\n"
    'local product = io.open("/sys/class/dmi/id/product_name", "r")\n'
    'local model = product and product:read("*l")\n'
    "if product then product:close() end\n"
    'if model ~= "Swift SF515-51T" then\n'
    '  o.bind("XF86TouchpadOff", "Disable touchpad", "hexciri-device-touchpad off", { locked = true })\n'
    "end\n"
)

if raw.count(old) != 1:
    raise SystemExit(f"bindings/media.lua: expected 1 match for XF86TouchpadOff, got {raw.count(old)}")

p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: default/hypr/bindings/media.lua (#25969)")
