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


# Upstream #23579: a rename command that resolves the device's real BlueZ
# object path and refuses when more than one adapter knows it.
edit('# omarchy:examples=hexciri bluetooth status | hexciri bluetooth scan | hexciri bluetooth connect "AirPods Pro" | hexciri bluetooth off\n',
     '# omarchy:subcommand=rename <device> <name> [--json] — Rename a Bluetooth device (name or MAC)\n'
     '# omarchy:examples=hexciri bluetooth status | hexciri bluetooth scan | hexciri bluetooth connect "AirPods Pro" | hexciri bluetooth rename "AirPods Pro" "My Earbuds" | hexciri bluetooth off\n',
     "metadata documents rename")

edit("  trust | untrust <device> [--json]       Trust or untrust a device\n",
     "  trust | untrust <device> [--json]       Trust or untrust a device\n"
     "  rename <device> <name> [--json]         Rename a device (name or MAC address)\n",
     "usage lists rename")

edit('    info["label"] = info["name"] or info["alias"] or addr\n',
     '    info["label"] = info["alias"] or info["name"] or addr\n',
     "label prefers the alias")

edit("def cmd_device_action(action: str, args: list[str], as_json: bool) -> int:\n",
     '''def set_device_alias(address: str, alias: str) -> None:
    suffix = "dev_" + address.replace(":", "_")
    proc = run_cmd(["busctl", "tree", "--list", "org.bluez"], timeout=5, check=True)
    pattern = re.compile(r"^/org/bluez/(hci\\d+)/" + re.escape(suffix) + r"$")
    matches: list[tuple[str, str]] = []
    for line in proc.stdout.splitlines():
        match = pattern.match(line.strip())
        if match:
            matches.append((match.group(1), line.strip()))
    if not matches:
        raise RuntimeError(f"Bluetooth device '{address}' not available")
    if len(matches) > 1:
        adapters = ", ".join(adapter for adapter, _ in matches)
        raise RuntimeError(f"Bluetooth device '{address}' is known to multiple adapters ({adapters}); cannot choose one to rename")
    path = matches[0][1]
    run_cmd(
        ["busctl", "set-property", "org.bluez", path, "org.bluez.Device1", "Alias", "s", alias],
        timeout=10,
        check=True,
    )


def cmd_rename(args: list[str], as_json: bool) -> int:
    pos = strip_double_dash(args)
    if len(pos) != 2:
        raise UsageError("Usage: hexciri bluetooth rename <device> <name>")
    name = pos[1].strip()
    if not name:
        raise UsageError("new device name must not be empty")
    if len(name.encode("utf-8")) > 248:
        raise UsageError("new device name must be at most 248 bytes")

    dev, known_in_bluez = resolve_device(pos[0])
    addr = dev["address"]
    if not known_in_bluez:
        raise RuntimeError(f"Bluetooth device '{addr}' not available")
    set_device_alias(addr, name)
    updated = read_device_info(addr) or {**dev, "alias": name}
    if as_json:
        print(json.dumps(updated))
    else:
        print(f"Renamed {dev['label']} ({addr}) to {name}")
    return 0


def cmd_device_action(action: str, args: list[str], as_json: bool) -> int:
''',
     "rename resolves the adapter")

edit('''    if cmd in ("info", "pair", "connect", "disconnect", "forget", "trust", "untrust"):
        return cmd_device_action(cmd, rest, as_json)
''',
     '''    if cmd in ("info", "pair", "connect", "disconnect", "forget", "trust", "untrust"):
        return cmd_device_action(cmd, rest, as_json)

    if cmd == "rename":
        return cmd_rename(rest, as_json)
''',
     "rename dispatch")

print("bluetooth rename: %d edits applied" % changed)
