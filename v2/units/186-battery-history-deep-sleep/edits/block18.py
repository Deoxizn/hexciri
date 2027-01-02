#!/usr/bin/env python3
"""Unit 186 block18: Upstream #26396 — prefer busctl ActiveProfile and skip redundant floor sweeps."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

edits = [
  ('bin/hexciri-powerprofiles-floor', '}\n\napply_floor() {\n  local floor=$1 uid pid\n\n  for uid in $(loginctl list-users --no-legend | awk \'{ print $1 }\'); do\n    for pid in $(pgrep -U "$uid"); do\n      # A process can exit between the listing and the write\n      uclampset -m "$floor" -a -p "$pid" >/dev/null 2>&1 || true\n    done\n  done\n}\n\napply_profile_floor() {\n  apply_floor "$(floor_for_profile "$(powerprofilesctl get)")"\n}\n\nmonitor() {\n', '}\n\napply_floor() {\n  local floor=$1 users uid pids pid rc status=0\n\n  users=$(loginctl list-users --no-legend) || return 1\n  while read -r uid _; do\n    [[ -n $uid ]] || continue\n    rc=0\n    pids=$(pgrep -U "$uid") || rc=$?\n    if (( rc == 0 )); then\n      while read -r pid; do\n        [[ -n $pid ]] || continue\n        # A process can exit between the listing and the write\n        uclampset -m "$floor" -a -p "$pid" >/dev/null 2>&1 || true\n      done <<<"$pids"\n    elif (( rc != 1 )); then\n      status=1\n    fi\n  done <<<"$users"\n  return "$status"\n}\n\n# Prefer direct D-Bus reads unless a caller shadowed powerprofilesctl earlier in\n# PATH without also providing busctl (for example in an integration test stub).\nuse_busctl() {\n  local rest="${PATH-}:" dir found_busctl=0 found_ppctl=0\n\n  while [[ -n $rest ]]; do\n    dir=${rest%%:*}\n    rest=${rest#*:}\n    dir=${dir:-.}\n    dir=${dir%/}\n    [[ -x $dir/busctl && ! -d $dir/busctl ]] && found_busctl=1\n    [[ -x $dir/powerprofilesctl && ! -d $dir/powerprofilesctl ]] && found_ppctl=1\n    if (( found_busctl )); then\n      return 0\n    elif (( found_ppctl )); then\n      return 1\n    fi\n  done\n  return 1\n}\n\nactive_profile() {\n  local svc reply re=\'^v[[:space:]]+s[[:space:]]+"([^"]+)"$\'\n\n  if use_busctl; then\n    for svc in org.freedesktop.UPower.PowerProfiles net.hadess.PowerProfiles; do\n      reply=$(busctl --timeout=1 call "$svc" "/${svc//.//}" org.freedesktop.DBus.Properties Get ss "$svc" ActiveProfile 2>/dev/null) || continue\n      if [[ $reply =~ $re ]]; then\n        printf \'%s\\n\' "${BASH_REMATCH[1]}"\n        return\n      fi\n    done\n  fi\n  powerprofilesctl get 2>/dev/null || true\n}\n\nlast_floor=""\n\napply_profile_floor() {\n  local mode=${1:-apply} floor\n\n  floor=$(floor_for_profile "$(active_profile)")\n  case $mode in\n    property)\n      [[ $floor == "$last_floor" ]] && return 0\n      ;;\n    session)\n      [[ $floor == 0 && $last_floor == 0 ]] && return 0\n      ;;\n  esac\n  if apply_floor "$floor"; then\n    last_floor=$floor\n    return 0\n  fi\n  last_floor=""\n  return 1\n}\n\nmonitor() {\n'),
  ('bin/hexciri-powerprofiles-floor', '  # dbus-monitor prints its first line once it is listening, so the first\n  # floor is applied then: a profile change before it would be missed\n  while IFS= read -r line; do\n    if (( !listening )) || [[ $line == signal* && ($line == *member=PropertiesChanged* || $line == *member=SessionNew*) ]]; then\n      listening=1\n      apply_profile_floor\n    fi\n  done < <(dbus-monitor --system \\\n    "type=\'signal\',sender=\'org.freedesktop.UPower.PowerProfiles\',path=\'/org/freedesktop/UPower/PowerProfiles\',interface=\'org.freedesktop.DBus.Properties\',member=\'PropertiesChanged\'" \\\n', '  # dbus-monitor prints its first line once it is listening, so the first\n  # floor is applied then: a profile change before it would be missed\n  while IFS= read -r line; do\n    if (( !listening )); then\n      listening=1\n      apply_profile_floor init || true\n    elif [[ $line == signal* && $line == *member=PropertiesChanged* ]]; then\n      apply_profile_floor property || true\n    elif [[ $line == signal* && $line == *member=SessionNew* ]]; then\n      apply_profile_floor session || true\n    fi\n  done < <(dbus-monitor --system \\\n    "type=\'signal\',sender=\'org.freedesktop.UPower.PowerProfiles\',path=\'/org/freedesktop/UPower/PowerProfiles\',interface=\'org.freedesktop.DBus.Properties\',member=\'PropertiesChanged\'" \\\n'),
]

changed = 0
for rel, old, new in edits:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if old not in raw and new in raw:
        continue
    if raw.count(old) != 1:
        raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}")
    p.write_text(raw.replace(old, new, 1), encoding="utf-8")
    changed += 1
    print(f"patched: {rel}")

if changed:
    print(f"{Path(__file__).name}: {changed} edit(s) applied")
else:
    print(f"{Path(__file__).name}: already present, skipping")
