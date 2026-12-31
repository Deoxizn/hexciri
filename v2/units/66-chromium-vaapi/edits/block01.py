#!/usr/bin/env python3
"""Unit 66 block01: Upstream #25954 — add bin/hexciri-chromium-remove-feature and remove AcceleratedVideoEncoder."""
import os
import subprocess
import sys
from pathlib import Path

fork = Path(sys.argv[1])
target = fork / "bin/hexciri-chromium-remove-feature"
content = r'''#!/bin/bash

# hexciri:summary=Remove a feature from --enable-features in the user's Chromium-based browser flags files
# hexciri:args=<feature>
# hexciri:hidden=true

set -euo pipefail

feature=${1:-}
if [[ ! $feature =~ ^[A-Za-z0-9]+$ ]]; then
  echo "Usage: hexciri-chromium-remove-feature <feature>" >&2
  exit 1
fi

exec /usr/bin/python3 -I - "$feature" "${XDG_CONFIG_HOME:-$HOME/.config}" <<'PY'
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile

feature, config = sys.argv[1:]
switch = "--enable-features="


def writable(path):
    # Respect protected dotfiles and directories even under a privileged caller.
    return path.stat().st_mode & 0o222 and os.access(path, os.W_OK)


def arguments(browser, line):
    # Follow the packaged launchers. Only Chromium interprets quotes and escapes.
    if browser == "chromium":
        raw = subprocess.check_output(["xargs", "-r", "printf", r"%s\0"],
                                      input=os.fsencode(line.replace("\r", "")))
        return os.fsdecode(raw).split("\0")[:-1]
    if browser.startswith("brave"):
        return [line]
    return re.findall(r"[^ \t]+", line)


def rewrite(browser, text):
    lines = []
    seen_switch = False
    for line in text.split("\n"):
        # Chrome drops only column-one comments. Edge passes every word.
        if ((browser == "chrome" and line.startswith("#")) or
                (browser not in ("chrome", "microsoft-edge-stable") and line.lstrip().startswith("#"))):
            lines.append(line)
            continue

        args = arguments(browser, line)
        updated = []
        for arg in args:
            if not arg.startswith(switch):
                updated.append(arg)
                continue
            items = arg[len(switch):].split(",")
            kept = [item for item in items if re.split("[:<]", item.strip(), maxsplit=1)[0] != feature]
            # Dropping a final override could turn earlier features back on.
            if kept or seen_switch:
                updated.append(switch + ",".join(kept))
                seen_switch = True

        if updated == args:
            lines.append(line)
        elif updated:
            if browser == "chromium":
                updated = [shlex.quote(arg) if not arg or re.search(r"""[\s"'\\]""", arg) else arg
                           for arg in updated]
                if updated[0].startswith("#"):
                    updated[0] = shlex.quote(updated[0])
            elif browser == "chrome" and updated[0].startswith("#"):
                updated[0] = " " + updated[0]
            lines.append(" ".join(updated))
    return "\n".join(lines)


status = 0
for browser in ("chromium", "chrome", "microsoft-edge-stable", "brave", "brave-origin"):
    path = Path(config) / f"{browser}-flags.conf"
    if not path.is_file():
        continue
    try:
        target = path.resolve(strict=True)
        try:
            original = os.fsdecode(target.read_bytes())
        except PermissionError:
            print(f"Skipping unreadable {path}", file=sys.stderr)
            status = status or 3
            continue
        updated = rewrite(browser, original)
        if updated == original:
            continue
        if not writable(target) or not writable(target.parent):
            print(f"Skipping protected flags file or directory: {path}", file=sys.stderr)
            status = status or 3
            continue
        with tempfile.NamedTemporaryFile(dir=target.parent, delete_on_close=False) as tmp:
            tmp.write(os.fsencode(updated))
            tmp.close()
            os.chmod(tmp.name, target.stat().st_mode & 0o777)
            os.replace(tmp.name, target)
    except subprocess.CalledProcessError as error:
        print(f"Skipping {path}: {error}", file=sys.stderr)
        status = status or 3
    except OSError as error:
        print(f"Cannot update {path}: {error}", file=sys.stderr)
        status = 1
sys.exit(status)
PY
'''

if target.exists() and target.read_text(encoding="utf-8") == content:
    os.chmod(target, 0o755)
    print("bin/hexciri-chromium-remove-feature: already patched (#25954), skipping")
else:
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(content, encoding="utf-8")
    os.chmod(target, 0o755)
    print("patched: bin/hexciri-chromium-remove-feature (#25954)")
