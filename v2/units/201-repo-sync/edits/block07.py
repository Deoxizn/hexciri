#!/usr/bin/env python3
"""Unit 201 block07: Upstream #26094 — load Hexciri environment for non-login CLI calls."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri"
raw = p.read_text(encoding="utf-8")
sentinel = "default/bash/env-bootstrap"
if sentinel in raw:
    print("bin/hexciri: already patched (#26094), skipping")
    raise SystemExit(0)

old = """#!/bin/bash

set -o pipefail

HEXCIRI_BIN_DIR="""
new = """#!/bin/bash

set -o pipefail

# SSH commands and cron can reach the packaged CLI without a login shell.
# Keep root's PATH free of user shims and leave an existing session alone.
if (( EUID != 0 )) && [[ -z ${HEXCIRI_PATH:-} && ${BASH_SOURCE[0]} -ef /usr/bin/hexciri ]]; then
  source /usr/share/hexciri/default/bash/env-bootstrap || exit 1

  # The router looks for commands beside itself, even after PATH changes.
  # Keep the packaged CLI reachable if a linked checkout moved.
  if [[ $HEXCIRI_PATH != "/usr/share/hexciri" && -f $HEXCIRI_PATH/bin/hexciri && -x $HEXCIRI_PATH/bin/hexciri ]]; then
    exec "$HEXCIRI_PATH/bin/hexciri" "$@"
  fi
fi

HEXCIRI_BIN_DIR="""
if raw.count(old) != 1:
    raise SystemExit(f"bin/hexciri: expected 1 match, got {raw.count(old)}")
p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: bin/hexciri (#26094)")
