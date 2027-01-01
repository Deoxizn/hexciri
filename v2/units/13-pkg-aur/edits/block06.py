#!/usr/bin/env python3
"""Unit 13 block06: Upstream #26154 — check every named package with a single pacman query."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def replace_file(rel: str, old: str, new: str, sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26154), skipping")
        return
    if raw.count(old) != 1:
        raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}")
    p.write_text(raw.replace(old, new, 1), encoding="utf-8")
    print(f"patched: {rel} (#26154)")


replace_file(
    "bin/hexciri-pkg-missing",
    """for pkg in "$@"; do
  if ! pacman -Q -- "$pkg" &>/dev/null; then
    exit 0
  fi
done

exit 1""",
    """# pacman -Q with no names lists every installed package, so an empty check
# stays false the way a per-package loop would.
if (( $# == 0 )); then
  exit 1
fi

# One query covers the whole list. pacman -Q already resolves provides, and it
# exits 0 only when every named package is installed.
if pacman -Q -- "$@" &>/dev/null; then
  exit 1
else
  exit 0
fi""",
    "One query covers the whole list.",
)

replace_file(
    "bin/hexciri-pkg-present",
    """for pkg in "$@"; do
  pacman -Q -- "$pkg" &>/dev/null || exit 1
done

exit 0""",
    """# pacman -Q with no names lists every installed package, so an empty check
# stays a no-op the way a per-package loop would.
if (( $# == 0 )); then
  exit 0
fi

# One query covers the whole list. pacman -Q already resolves provides, and it
# exits 0 only when every named package is installed.
if pacman -Q -- "$@" &>/dev/null; then
  exit 0
else
  exit 1
fi""",
    "One query covers the whole list.",
)
