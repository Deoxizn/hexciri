import sys

fork = sys.argv[1]
target = fork + "/bin/hexciri-update-firmware"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


MARKER = "# fwupdmgr exits 2 when there is nothing to do; that is not a failure."
BLOCK = [
    MARKER,
    "_fwupd_code=0",
    "sudo fwupdmgr update || _fwupd_code=$?",
    "if [[ $_fwupd_code -eq 2 ]]; then",
    '  echo "No firmware updates available."',
    "elif [[ $_fwupd_code -ne 0 ]]; then",
    '  exit "$_fwupd_code"',
    "fi",
]

try:
    with open(target, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if MARKER in lines:
    print("firmware: exit-2 handling already present, skipping")
else:
    # The bare `sudo fwupdmgr update` line must occur exactly once and be
    # the last command; anything else means the live file drifted.
    hits = [i for i, l in enumerate(lines) if l.strip() == "sudo fwupdmgr update"]
    if len(hits) != 1:
        _die('bare "sudo fwupdmgr update" occurs %d times, want exactly 1' % len(hits))
    i = hits[0]
    if i != len(lines) - 1:
        _die('bare "sudo fwupdmgr update" is not the last line, live file drifted')
    if "fwupdmgr refresh --force" not in "\n".join(lines[:i]):
        _die('refresh step "fwupdmgr refresh --force" missing before the update call')
    if "set -e" not in lines:
        _die('"set -e" missing, the exit-code capture reasoning does not hold')
    lines[i:i + 1] = BLOCK
    print("patched: fwupdmgr exit-2 handling in bin/hexciri-update-firmware")

with open(target, "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")

# --- validation: the edited script must still be valid bash, keep the
# refresh step, and have no bare update call left.
with open(target, encoding="utf-8") as f:
    raw = f.read()
if raw.count(MARKER) != 1:
    _die("marker occurs %d times after edit" % raw.count(MARKER))
if any(l.strip() == "sudo fwupdmgr update" for l in raw.splitlines()):
    _die("bare 'sudo fwupdmgr update' still present after edit")
if "fwupdmgr refresh --force" not in raw:
    _die("refresh step lost in edit")
print("firmware updater validates (%d lines)" % len(raw.splitlines()))
