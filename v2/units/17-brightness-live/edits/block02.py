#!/usr/bin/env python3
"""Unit 17 block02: Upstream #26146 + #26212 — DDC link disconnect and sleeping monitor handling."""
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
    "bin/hexciri-brightness-display",
    [
        (
            """monitor_may_have_ddc() {
  local displays_conf=/usr/share/hexciri-platform/displays.conf directive argument
  [[ -r $displays_conf ]] || return 0

  while IFS=$' \\t\\r' read -r directive argument || [[ -n $directive ]]; do
    if [[ $directive == "ddc-require-connector-ddc" && -z $argument ]]; then
      compgen -G "/sys/class/drm/card*-$monitor/ddc" >/dev/null
      return
    fi
  done <"$displays_conf"
  return 0
}""",
            """monitor_may_have_ddc() {
  local displays_conf=/usr/share/hexciri-platform/displays.conf directive argument ddc status
  [[ -r $displays_conf ]] || return 0

  while IFS=$' \\t\\r' read -r directive argument || [[ -n $directive ]]; do
    if [[ $directive == "ddc-require-connector-ddc" && -z $argument ]]; then
      # Some drivers keep the ddc link even after unplug. Another card can
      # have a connector of the same name, so check each link's own status.
      for ddc in /sys/class/drm/card*-"$monitor"/ddc; do
        [[ -e $ddc ]] || continue
        status="${ddc%/*}/status"
        [[ -r $status && $(<"$status") == "disconnected" ]] || return 0
      done
      return 1
    fi
  done <"$displays_conf"
  return 0
}""",
        ),
    ],
    "check each link's own status",
    "#26146",
)

patch_file(
    "bin/hexciri-brightness-display-ddc",
    [
        (
            """cache_unavailable() {
  mkdir -p "$cache_dir" 2>/dev/null || true
  printf 'unavailable %s\\n' "$(date +%s)" >"$cache_file" 2>/dev/null || true
}""",
            """monitor_asleep() {
  local status connector=""

  for status in /sys/class/drm/card*-"$monitor"/status; do
    [[ -e $status ]] || continue
    [[ -r $status ]] || return 1
    [[ $(<"$status") == "connected" ]] || continue
    [[ -z $connector ]] || return 1
    connector="${status%/status}"
  done

  [[ -n $connector && -r $connector/dpms ]] || return 1
  case $(<"$connector/dpms") in
    Off|Standby|Suspend) return 0 ;;
    *) return 1 ;;
  esac
}

cache_unavailable() {
  # A brightness key can wake the display before its DDC read times out.
  if (( started_asleep )) || monitor_asleep; then
    rm -f "$cache_file"
    return
  fi

  mkdir -p "$cache_dir" 2>/dev/null || true
  printf 'unavailable %s\\n' "$(date +%s)" >"$cache_file" 2>/dev/null || true
}""",
        ),
        (
            """range_cached_at=""

if [[ -z $step ]]; then""",
            """range_cached_at=""

started_asleep=0
if monitor_asleep; then
  [[ -n $step ]] || exit 1
  started_asleep=1
fi

if [[ -z $step ]]; then""",
        ),
    ],
    "monitor_asleep()",
    "#26212",
)
