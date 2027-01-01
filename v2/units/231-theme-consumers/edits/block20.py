#!/usr/bin/env python3
"""Unit 231 block20: Upstream #26185 — recognize systemd-networkd Ethernet in network panel."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "shell/plugins/panels/network/Panel.qml"
raw = p.read_text(encoding="utf-8")
sentinel = "systemd-networkd hosts run without NetworkManager"
if sentinel in raw:
    print("shell/plugins/panels/network/Panel.qml: already patched (#26185), skipping")
    raise SystemExit(0)

old = """    if (wifiDevice && wifiDevice.connected) return "wifi"
    return "disconnected\""""
new = """    if (wifiDevice && wifiDevice.connected) return "wifi"
    // Cloud VMs and other systemd-networkd hosts run without NetworkManager,
    // so fall back to the active wired route reported by hexciri-network-status.
    if (!networkManagerAvailable && info.type === "ethernet" && info.iface) return "ethernet"
    return "disconnected\""""
if raw.count(old) != 1:
    raise SystemExit(f"shell/plugins/panels/network/Panel.qml: expected 1 match, got {raw.count(old)}")
p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: shell/plugins/panels/network/Panel.qml (#26185)")
