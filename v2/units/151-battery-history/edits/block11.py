#!/usr/bin/env python3
"""Unit 151 block11: Upstream #25916 — let users skip DDC brightness probes that blank external monitors."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-brightness-display-ddc"
raw = p.read_text(encoding="utf-8")

sentinel = "hexciri-toggle-enabled skip-ddc"
if sentinel in raw:
    print("bin/hexciri-brightness-display-ddc: already patched (#25916), skipping")
    sys.exit(0)

old = 'cache_dir="${XDG_RUNTIME_DIR:-/tmp}/hexciri-brightness-display-ddc"\n'
new = (
    "# Detect scans every bus, so even a request for another monitor can drop a\n"
    "# fragile display link. Skip cached reads and writes on those setups too.\n"
    "hexciri-toggle-enabled skip-ddc && exit 1\n\n"
    + old
)

if raw.count(old) != 1:
    raise SystemExit(f"hexciri-brightness-display-ddc: expected 1 match for cache_dir, got {raw.count(old)}")

p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: bin/hexciri-brightness-display-ddc (#25916)")
