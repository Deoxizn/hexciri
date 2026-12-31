#!/usr/bin/env python3
"""Unit 08 block14: Upstream #26046 — keep restoring files when one package rollback move fails."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-update-system-pkgs-when-conflicted"
raw = p.read_text(encoding="utf-8")

old = (
    '  for path in "${restorable[@]}"; do\n'
    '    sudo mv -T "$replaced$path" "$path"\n'
    '    echo "  $path"\n'
    '  done\n'
)
new = (
    '  for path in "${restorable[@]}"; do\n'
    '    if sudo mv -T "$replaced$path" "$path"; then\n'
    '      echo "  $path"\n'
    '    else\n'
    '      echo "  failed to restore $path (check backup at $replaced$path)" >&2\n'
    '    fi\n'
    '  done\n'
)

if new in raw:
    print("bin/hexciri-update-system-pkgs-when-conflicted: already patched (#26046), skipping")
    sys.exit(0)
if raw.count(old) != 1:
    raise SystemExit(f"hexciri-update-system-pkgs-when-conflicted: expected 1 match, got {raw.count(old)}")

p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: bin/hexciri-update-system-pkgs-when-conflicted (#26046)")
