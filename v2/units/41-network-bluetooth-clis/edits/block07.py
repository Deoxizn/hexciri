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


edit('\n"""Human- and agent-friendly CLI for Bluetooth management via BlueZ."""\n\nimport json\nimport os\nimport re\n',
     '\n"""Human- and agent-friendly CLI for Bluetooth management via BlueZ."""\n\nimport contextlib\nimport fcntl\nimport json\nimport os\nimport re\n',
     'pairing lock hunk 1')

edit('        info = read_controller_show(addr)\n        info["address"] = addr\n        info["default"] = is_default\n        if not info["name"]:\n            info["name"] = tail\n        if not info["alias"]:\n',
     '        info = read_controller_show(addr)\n        info["address"] = addr\n        info["default"] = is_default\n        info["pairable"] = bool(info["pairable"])\n        if not info["name"]:\n            info["name"] = tail\n        if not info["alias"]:\n',
     'pairing lock hunk 2')

edit('        "default": False,\n        "powered": False,\n        "discoverable": False,\n        "pairable": False,\n        "discovering": False,\n    }\n    if proc.returncode != 0:\n',
     '        "default": False,\n        "powered": False,\n        "discoverable": False,\n        "pairable": None,\n        "discovering": False,\n    }\n    if proc.returncode != 0:\n',
     'pairing lock hunk 3')

edit('            info["powered"] = v.lower() == "yes"\n        elif k == "Discoverable":\n            info["discoverable"] = v.lower() == "yes"\n        elif k == "Pairable":\n            info["pairable"] = v.lower() == "yes"\n        elif k == "Discovering":\n            info["discovering"] = v.lower() == "yes"\n',
     '            info["powered"] = v.lower() == "yes"\n        elif k == "Discoverable":\n            info["discoverable"] = v.lower() == "yes"\n        elif k == "Pairable" and v.lower() in ("yes", "no"):\n            info["pairable"] = v.lower() == "yes"\n        elif k == "Discovering":\n            info["discovering"] = v.lower() == "yes"\n',
     'pairing lock hunk 4')

edit('    if any_powered(ctrls):\n        return\n    run_cmd([power_bin(), "on"], timeout=15, check=True)\n\n\ndef wait_powered_off() -> None:\n',
     '    if any_powered(ctrls):\n        return\n    run_cmd([power_bin(), "on"], timeout=15, check=True)\n\n\n@contextlib.contextmanager\ndef pairable_adapter():\n    pairable = read_controller_show()["pairable"]\n    if pairable is None:\n        raise RuntimeError("could not read pairability of the default Bluetooth adapter")\n    try:\n        if not pairable:\n            bt_cmd(["pairable", "on"], timeout=10, check=True)\n        yield\n    finally:\n        if not pairable:\n            try:\n                bt_cmd(["pairable", "off"], timeout=10, check=True)\n            except RuntimeError as exc:\n                raise RuntimeError(f"could not restore Bluetooth pairability: {exc}") from exc\n\n\n@contextlib.contextmanager\ndef pair_lock():\n    uid = os.getuid()\n    runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{uid}"\n    dir_fd = os.open(runtime_dir, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)\n    try:\n        info = os.fstat(dir_fd)\n        if info.st_uid != uid or info.st_mode & 0o022:\n            raise RuntimeError("Bluetooth pairing requires a user-owned runtime directory")\n        fd = os.open(\n            "omarchy-bluetooth-pair.lock",\n            os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW,\n            0o600,\n            dir_fd=dir_fd,\n        )\n    finally:\n        os.close(dir_fd)\n    try:\n        fcntl.flock(fd, fcntl.LOCK_EX)\n        yield\n    finally:\n        os.close(fd)\n\n\ndef pair_lock_acquire():\n    """Hold the adapter-wide pairing lock for the rest of the process.\n\n    flock is released when the process exits, so a crashed pair recovers.\n    """\n    lock = pair_lock()\n    lock.__enter__()\n    return lock\n\n\ndef wait_powered_off() -> None:\n',
     'pairing lock hunk 5')

edit('        time.sleep(0.15)\n\n\ndef read_device_info(address: str, fallback_name: str = "") -> dict | None:\n    addr = normalize_mac(address)\n    proc = bt_cmd(["info", addr], timeout=5)\n    text = strip_ansi(proc.stdout)\n    if proc.returncode != 0 or f"Device {addr} not available" in text:\n        return None\n    info = {\n        "address": addr,\n        "name": "",\n',
     '        time.sleep(0.15)\n\n\ndef read_device_state(address: str, fallback_name: str = "") -> tuple[dict | None, bool]:\n    addr = normalize_mac(address)\n    proc = bt_cmd(["info", addr], timeout=5)\n    text = strip_ansi(proc.stdout)\n    if proc.returncode != 0 or f"Device {addr} not available" in text:\n        return None, False\n    bonded_reported = False\n    info = {\n        "address": addr,\n        "name": "",\n',
     'pairing lock hunk 6')

edit('        elif k == "Paired":\n            info["paired"] = v.lower() == "yes"\n        elif k == "Bonded":\n            info["bonded"] = v.lower() == "yes"\n        elif k == "Trusted":\n            info["trusted"] = v.lower() == "yes"\n',
     '        elif k == "Paired":\n            info["paired"] = v.lower() == "yes"\n        elif k == "Bonded":\n            bonded_reported = True\n            info["bonded"] = v.lower() == "yes"\n        elif k == "Trusted":\n            info["trusted"] = v.lower() == "yes"\n',
     'pairing lock hunk 7')

edit('        return 0\n\n    if action == "pair":\n        ensure_powered()\n        if not dev["paired"]:\n            restore_pairable = not read_controller_show()["pairable"]\n',
     '        return 0\n\n    if action == "pair":\n        _pair_lock = pair_lock_acquire()\n        ensure_powered()\n        if not dev["paired"]:\n            restore_pairable = not read_controller_show()["pairable"]\n',
     'pairing lock hunk 8')

edit('    if action == "connect":\n        ensure_powered()\n        if dev["paired"] and not dev["trusted"]:\n            bt_cmd(["trust", addr], timeout=10, check=False)\n        bt_cmd(["--timeout", "20", "connect", addr], timeout=25, check=True)\n        updated = read_device_info(addr)\n        if not updated or not updated["connected"]:\n',
     '    if action == "connect":\n        ensure_powered()\n        if dev["paired"] and not dev["trusted"]:\n            current, bonded_reported = read_device_state(addr)\n            if current and current["paired"] and (current["bonded"] or not bonded_reported):\n                bt_cmd(["trust", addr], timeout=10, check=False)\n        bt_cmd(["--timeout", "20", "connect", addr], timeout=25, check=True)\n        updated = read_device_info(addr)\n        if not updated or not updated["connected"]:\n',
     'pairing lock hunk 9')

print("pairing lock: %d edits applied" % changed)
