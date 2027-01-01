#!/usr/bin/env python3
"""Unit 186 block15: Upstream #26164 — keep battery health readings in matching units."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-battery-status"
raw = p.read_text(encoding="utf-8")
sentinel = "for kind in energy charge; do"
if sentinel in raw:
    print("bin/hexciri-battery-status: already patched (#26164), skipping")
    raise SystemExit(0)

old = """    sysfs_full=$(read_sysfs_number "$battery_path/energy_full" || read_sysfs_number "$battery_path/charge_full" || true)
    sysfs_design=$(read_sysfs_number "$battery_path/energy_full_design" || read_sysfs_number "$battery_path/charge_full_design" || true)
    health=$(compute_health "$sysfs_full" "$sysfs_design" "")"""
new = """    # Compare a pair in the same unit, either µWh or µAh.
    for kind in energy charge; do
      sysfs_full=$(read_sysfs_number "$battery_path/${kind}_full") || continue
      sysfs_design=$(read_sysfs_number "$battery_path/${kind}_full_design") || continue
      health=$(compute_health "$sysfs_full" "$sysfs_design" "")
      [[ -n $health ]] && break
    done"""
if raw.count(old) != 1:
    raise SystemExit(f"bin/hexciri-battery-status: expected 1 match, got {raw.count(old)}")
p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: bin/hexciri-battery-status (#26164)")
