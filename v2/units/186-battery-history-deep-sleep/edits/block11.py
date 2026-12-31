#!/usr/bin/env python3
"""Unit 186 block11: Upstream #26066 — record hibernation separately during suspend-then-hibernate."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "default/systemd/system-sleep/hexciri-sleep-stats"
raw = p.read_text(encoding="utf-8")

new_line = 'sleep_type="${SYSTEMD_SLEEP_ACTION:-${2:-suspend}}"'
old_line = 'sleep_type="${2:-suspend}"'

if new_line in raw:
    print("default/systemd/system-sleep/hexciri-sleep-stats: already patched (#26066), skipping")
    sys.exit(0)
if raw.count(old_line) != 1:
    raise SystemExit(f"hexciri-sleep-stats: expected 1 match for {old_line!r}, got {raw.count(old_line)}")

p.write_text(raw.replace(old_line, new_line, 1), encoding="utf-8")
print("patched: default/systemd/system-sleep/hexciri-sleep-stats (#26066)")
