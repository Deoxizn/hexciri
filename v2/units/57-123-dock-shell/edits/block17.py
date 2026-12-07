import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-refresh-dock"

CONTENT = r"""#!/bin/bash

# omarchy:summary=Reset the dock to the Hexciri default settings and pinned apps (backs up your shell.json).

set -euo pipefail

config_file="$HOME/.config/hexciri/shell.json"
backup_file="$config_file.bak.$(date +%s)"

# A second refresh within the same second leaves the first one's backup alone.
if [[ -f $config_file && ! -e $backup_file ]]; then
  cp -f "$config_file" "$backup_file"
fi

hexciri-dock defaults

if [[ -f $backup_file ]] && cmp -s "$config_file" "$backup_file"; then
  rm "$backup_file"
fi
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


if os.path.exists(target):
    with open(target, encoding="utf-8") as f:
        existing = f.read()
    if existing == CONTENT:
        print("bin/hexciri-refresh-dock already present, skipping")
        sys.exit(0)
    _die("bin/hexciri-refresh-dock exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o755)
print("patched: bin/hexciri-refresh-dock created (19 lines)")
