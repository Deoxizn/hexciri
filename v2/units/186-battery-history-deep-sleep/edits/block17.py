#!/usr/bin/env python3
"""Unit 186 block17: Upstream #26215 — invoke hexciri-hook powerprofile-set on profile changes."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26215), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#26215)")


patch_file(
    "bin/hexciri-powerprofiles-cycle",
    [
        (
            'HEXCIRI_POWERPROFILES_LOCKED=1 hexciri-powerprofiles-set autodetect "$next_profile"',
            """if [[ $(busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery 2>/dev/null || true) == "b true" ]]; then
  source=battery
else
  source=ac
fi

HEXCIRI_POWERPROFILES_LOCKED=1 hexciri-powerprofiles-set "$source" "$next_profile"
exec {lock_fd}>&-""",
        ),
        (
            '  hexciri-osd -i "$icon" -m "$label"\nfi',
            """  hexciri-osd -i "$icon" -m "$label"
fi

HEXCIRI_POWERPROFILES_LOCKED=0 hexciri-hook powerprofile-set "$next_profile" "$source" </dev/null || true""",
        ),
    ],
    "hexciri-hook powerprofile-set",
)

patch_file(
    "bin/hexciri-powerprofiles-set",
    [
        (
            """if (( apply_profile )); then
  HEXCIRI_POWERPROFILES_LOCKED=0 hexciri-shell -q battery refreshPowerProfile >/dev/null 2>&1 || true
fi""",
            """# Release the lock before notifying the shell or running user hooks so they
# cannot hold it open or deadlock if they invoke hexciri-powerprofiles-set.
# Callers passing HEXCIRI_POWERPROFILES_LOCKED=1 own the lock and dispatch
# the hook themselves after releasing it.
if [[ ${HEXCIRI_POWERPROFILES_LOCKED:-0} != "1" ]]; then
  exec {lock_fd}>&-
fi

if (( apply_profile )); then
  HEXCIRI_POWERPROFILES_LOCKED=0 hexciri-shell -q battery refreshPowerProfile >/dev/null 2>&1 || true
fi

if [[ ${HEXCIRI_POWERPROFILES_LOCKED:-0} != "1" ]]; then
  HEXCIRI_POWERPROFILES_LOCKED=0 hexciri-hook powerprofile-set "$profile" "$action" </dev/null || true
fi""",
        ),
    ],
    "hexciri-hook powerprofile-set",
)
