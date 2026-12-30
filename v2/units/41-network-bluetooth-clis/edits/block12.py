import sys

root = sys.argv[1]

# network-band (bash)
fp = root + "/bin/hexciri-network-band"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = "    awk -F: '$2 == \"wifi\" && $3 == \"connected\" { print $1; exit }'\n"
new1 = "    awk -F: '$2 == \"wifi\" && ($3 == \"connected\" || $3 == \"connected (externally)\") { print $1; exit }'\n"
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if new1 not in s:
        sys.exit("ERROR: network-band wifi_device anchor not found")

old2 = "wifi_profile() {\n  nm_get GENERAL.CONNECTION device show \"$1\"\n}\n"
new2 = ("wifi_profile() {\n"
        "  local profile\n"
        "  if profile=$(nm_get GENERAL.CONNECTION device show \"$1\") && [[ $profile != \"--\" ]]; then\n"
        "    printf '%s\\n' \"$profile\"\n"
        "  fi\n"
        "}\n")
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "if profile=$(nm_get GENERAL.CONNECTION" not in s:
        sys.exit("ERROR: network-band wifi_profile anchor not found")

old3 = '    echo "Error: no active Wi-Fi connection profile." >&2\n'
new3 = '    echo "Error: could not find an active Wi-Fi connection profile." >&2\n'
if old3 in s:
    s = s.replace(old3, new3, 1)

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: network-band recognizes external Wi-Fi adapters (#25448)")

# network-wifi (python)
fp = root + "/bin/hexciri-network-wifi"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old4 = 'IDLE_DEVICE_STATES = {"disconnected", "unavailable", "unmanaged"}\n'
new4 = ('CONNECTED_DEVICE_STATES = {"connected", "connected (externally)"}\n'
        'IDLE_DEVICE_STATES = {"disconnected", "unavailable", "unmanaged"}\n')
if old4 in s:
    s = s.replace(old4, new4, 1)
else:
    if "CONNECTED_DEVICE_STATES" not in s:
        sys.exit("ERROR: network-wifi CONNECTED_DEVICE_STATES anchor not found")

s = s.replace('        if d["state"] == "connected":\n            return d\n',
              '        if d["state"] in CONNECTED_DEVICE_STATES:\n            return d\n', 1)
s = s.replace('    connected = enabled and dev["state"] == "connected"\n',
              '    connected = enabled and dev["state"] in CONNECTED_DEVICE_STATES\n', 1)
s = s.replace('        if dev is None or dev["state"] != "connected":\n',
              '        if dev is None or dev["state"] not in CONNECTED_DEVICE_STATES:\n', 1)

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: network-wifi recognizes external Wi-Fi adapters (#25448)")
