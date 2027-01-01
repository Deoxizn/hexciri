#!/usr/bin/env python3
"""Unit 217 block03: Upstream #26150 + #26141 — monitor layout rotation & independent external check."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str, label: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched ({label}), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} ({label})")


patch_file(
    "bin/hexciri-hyprland-monitor-layout",
    [
        (
            """      | unpile
      | (map(.x = .ox | .y = .oy)) as $old
      | if piled and ($old | piled | not) then $old else . end""",
            """      | . as $shifted | unpile
      | ($shifted | map(.x = ([.ox, .x] | max) | .y = ([.oy, .y] | max))) as $apart
      | if piled and ($apart | piled | not) then $apart else . end""",
        ),
    ],
    "as $apart",
    "#26150",
)

patch_file(
    "bin/hexciri-hyprland-monitor-external-active",
    [
        (
            """# omarchy:summary=Check whether an external monitor is active in Hyprland
# omarchy:hidden=true

# Hyprland stands in a FALLBACK output when no real monitor is enabled. It is
# not an external display, so counting it would keep the internal panel off
# after the last external monitor is unplugged.
#
# Exits 0 active, 1 not, 2 when the compositor cannot say.
monitors=$(hyprctl monitors all -j 2>/dev/null) || exit 2

state=$(jq 'if type != "array" then error("expected array") elif any(.[]; (.name | test("^(eDP|LVDS|DSI)-") | not) and .name != "FALLBACK" and .disabled == false) then 0 else 1 end' \\
  <<<"$monitors" 2>/dev/null) || exit 2""",
            """# omarchy:summary=Check whether an external monitor is active in Hyprland
# omarchy:args=[--independent]
# omarchy:hidden=true

# Hyprland stands in a FALLBACK output when no real monitor is enabled. It is
# not an external display, so counting it would keep the internal panel off
# after the last external monitor is unplugged.
#
# Recovery must also see mirrors. To turn the laptop panel off, require an
# independent output in the active list. After a failed modeset an enabled
# output can remain in the full inventory alone (#21380).
# Exits 0 active, 1 not, 2 when the compositor cannot say.
scope=(all)
[[ ${1:-} == "--independent" ]] && scope=()
monitors=$(hyprctl monitors "${scope[@]}" -j 2>/dev/null) || exit 2

state=$(jq '
  if type != "array" or any(.[];
    (.name | type != "string" or length == 0) or (.disabled | type != "boolean")
  ) then 2
  elif any(.[]; (.name | test("^(eDP|LVDS|DSI)-") | not) and .name != "FALLBACK" and .disabled == false) then 0
  else 1 end
' <<<"$monitors" 2>/dev/null) || exit 2""",
        ),
    ],
    "--independent",
    "#26141",
)

patch_file(
    "bin/hexciri-hyprland-monitor-internal",
    [
        (
            "  if ! hexciri-hyprland-monitor-external-active; then",
            "  if ! hexciri-hyprland-monitor-external-active --independent; then",
        ),
    ],
    "hexciri-hyprland-monitor-external-active --independent",
    "#26141",
)
