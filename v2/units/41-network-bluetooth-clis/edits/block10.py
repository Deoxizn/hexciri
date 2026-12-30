import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-bluetooth"

with open(fp, encoding="utf-8") as f:
    s = f.read()

MARKER = "def connected_devices() -> list[dict]:"
if MARKER in s:
    print("bluetooth connected_devices: already present, skipping")
    sys.exit(0)

# 1. Add connected_devices() after resolve_device().
old1 = ('    raise RuntimeError(f"Bluetooth device \'{query}\' not found (run `hexciri bluetooth scan` first)")\n'
        '\n'
        '\n'
        'def read_status() -> dict:')
new1 = ('    raise RuntimeError(f"Bluetooth device \'{query}\' not found (run `hexciri bluetooth scan` first)")\n'
        '\n'
        '\n'
        'def connected_devices() -> list[dict]:\n'
        '    # A device can disconnect between "devices Connected" and its "info" reply.\n'
        '    devices = list_devices(include_unnamed=True, filters=["Connected"])\n'
        '    return [d for d in devices if d["connected"]]\n'
        '\n'
        '\n'
        'def read_status() -> dict:')
if s.count(old1) != 1:
    sys.exit("ERROR: bluetooth resolve_device anchor occurs %d times, want 1" % s.count(old1))
s = s.replace(old1, new1, 1)
print("patched: bluetooth adds connected_devices()")

# 2. read_status uses connected_devices().
old2 = ('    connected = (\n'
        '        list_devices(include_unnamed=True, filters=["Connected"])\n'
        '        if powered\n'
        '        else []\n'
        '    )\n')
new2 = ('    connected = connected_devices() if powered else []\n')
if s.count(old2) != 1:
    sys.exit("ERROR: bluetooth read_status anchor occurs %d times, want 1" % s.count(old2))
s = s.replace(old2, new2, 1)
print("patched: bluetooth read_status uses connected_devices()")

# 3. cmd_list uses connected_devices() and drops the redundant filter.
old3 = ('    if connected_only:\n'
        '        devices = list_devices(include_unnamed=True, filters=["Connected"])\n'
        '    elif paired_only:\n')
new3 = ('    if connected_only:\n'
        '        devices = connected_devices()\n'
        '    elif paired_only:\n')
if s.count(old3) != 1:
    sys.exit("ERROR: bluetooth cmd_list anchor occurs %d times, want 1" % s.count(old3))
s = s.replace(old3, new3, 1)
print("patched: bluetooth cmd_list uses connected_devices()")

old4 = ('    if connected_only:\n'
        '        devices = [d for d in devices if d["connected"]]\n'
        '    if paired_only:\n')
new4 = ('    if paired_only:\n')
if s.count(old4) != 1:
    sys.exit("ERROR: bluetooth cmd_list filter anchor occurs %d times, want 1" % s.count(old4))
s = s.replace(old4, new4, 1)
print("patched: bluetooth cmd_list drops redundant connected filter")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
