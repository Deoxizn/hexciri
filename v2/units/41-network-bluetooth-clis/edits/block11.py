import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-network-ethernet"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# Hunk 1
old1 = """    profiles = saved_ethernet_profiles()
    devs = ethernet_devices()

    if target:
        for p in profiles:
            if p["uuid"] == target or p["name"] == target:
                return p, p["device"] or p["interface"] or None
        for d in devs:
            if d["device"] == target:
"""
new1 = """    profiles = saved_ethernet_profiles()

    if target:
        for p in profiles:
            if p["uuid"] == target or p["name"] == target:
                return p, p["device"] or p["interface"] or None
        for d in ethernet_devices():
            if d["device"] == target:
"""
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "for d in ethernet_devices():" not in s:
        sys.exit("ERROR: network-ethernet hunk1 anchor not found")

# Hunk 2
old2 = """    target = pos[0] if pos else None
    devs = ethernet_devices()
    profiles = saved_ethernet_profiles()

    if target:
        matched_dev = next((d for d in devs if d["device"] == target), None)
        if matched_dev:
            run_cmd(["nmcli", "device", "connect", matched_dev["device"]], check=True)
            chosen_iface = matched_dev["device"]
        else:
            matched_prof = next((p for p in profiles if p["uuid"] == target or p["name"] == target), None)
"""
new2 = """    target = pos[0] if pos else None

    if target:
        matched_dev = next((d for d in ethernet_devices() if d["device"] == target), None)
        if matched_dev:
            run_cmd(["nmcli", "device", "connect", matched_dev["device"]], check=True)
            chosen_iface = matched_dev["device"]
        else:
            profiles = saved_ethernet_profiles()
            matched_prof = next((p for p in profiles if p["uuid"] == target or p["name"] == target), None)
"""
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "profiles = saved_ethernet_profiles()\n            matched_prof" not in s:
        sys.exit("ERROR: network-ethernet hunk2 anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: network-ethernet skips redundant lookups (#25386)")
