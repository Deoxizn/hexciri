#!/usr/bin/env python3
"""Unit 149 block01: Upstream #25971 — suggest checking Xbox controller firmware before changing Bluetooth privacy."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-apply-bluetooth-privacy"
raw = p.read_text(encoding="utf-8")

sentinel = "check for a firmware update first"
if sentinel in raw:
    print("bin/hexciri-apply-bluetooth-privacy: already patched (#25971), skipping")
    sys.exit(0)

pairs = [
    (
        "# hexciri:summary=Turn on BlueZ device privacy so Bluetooth LE controllers keep their pairing\n",
        "# hexciri:summary=Turn on BlueZ device privacy for controllers that need the host's identity key\n",
    ),
    (
        "# address) out of the keys it distributes when pairing over Bluetooth LE. Xbox\n"
        "# Wireless Controllers on BLE firmware 5.x complete such a pairing but discard\n"
        '# it: the light keeps flashing, and every reconnect fails with "PIN or Key\n',
        "# address) out of the keys it distributes when pairing over Bluetooth LE. Some\n"
        "# Xbox Wireless Controllers with older firmware complete such a pairing but\n"
        '# discard it: the light keeps flashing, and every reconnect fails with "PIN or Key\n',
    ),
    (
        '  echo "Bluetooth privacy is turned off in $conf; leaving it. Bluetooth LE Xbox controllers won\'t keep their pairing until it is set to device."\n',
        '  echo "Leaving Privacy = off in $conf."\n'
        '  echo "If your Xbox controller won\'t reconnect, check for a firmware update first. After updating, forget the controller and pair it again."\n'
        '  echo "If you can\'t update or it still won\'t reconnect, Privacy = device may help with older firmware. You may need to pair other Bluetooth LE devices again."\n',
    ),
]

for old, new in pairs:
    if raw.count(old) != 1:
        raise SystemExit(f"hexciri-apply-bluetooth-privacy: expected 1 match, got {raw.count(old)}:\n{old}")
    raw = raw.replace(old, new, 1)

p.write_text(raw, encoding="utf-8")
print("patched: bin/hexciri-apply-bluetooth-privacy (#25971)")
