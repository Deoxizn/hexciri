import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-bluetooth"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Upstream #23636: a controller that is not pairable silently fails the pair,
# and a "Paired: yes / Bonded: no" result must not be trusted or connected.
edit('''def read_controller_show(address: str) -> dict:
    proc = bt_cmd(["show", address], timeout=5)
''',
     '''def read_controller_show(address: str = "") -> dict:
    proc = bt_cmd(["show", address] if address else ["show"], timeout=5)
''',
     "controller show without an address")

edit('''        if not dev["paired"]:
            bt_cmd(["--timeout", "20", "pair", addr], timeout=25, check=True)
            after_pair = read_device_info(addr)
            if not after_pair or not after_pair["paired"]:
                raise RuntimeError(f"timed out pairing with {label} ({addr})")
''',
     '''        if not dev["paired"]:
            restore_pairable = not read_controller_show()["pairable"]
            if restore_pairable:
                bt_cmd(["pairable", "on"], timeout=10, check=True)
            try:
                bt_cmd(["--timeout", "20", "pair", addr], timeout=25, check=True)
            finally:
                if restore_pairable:
                    bt_cmd(["pairable", "off"], timeout=10, check=True)
            dev = read_device_info(addr)
            if not dev or not dev["paired"]:
                raise RuntimeError(f"timed out pairing with {label} ({addr})")
        if not dev["bonded"]:
            raise RuntimeError(f"pairing did not save a bond for {label} ({addr})")
''',
     "pair requires a bond before trust")

print("bluetooth bond guard: %d edits applied" % changed)
