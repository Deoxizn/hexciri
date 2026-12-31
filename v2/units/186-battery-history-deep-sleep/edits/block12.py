#!/usr/bin/env python3
"""Unit 55 block09: Upstream #26006 — add JSON output to hexciri battery status."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-battery-status"
raw = p.read_text(encoding="utf-8")

sentinel = 'output == "--json"'
if sentinel in raw:
    print("bin/hexciri-battery-status: already patched (#26006), skipping")
    sys.exit(0)

pairs = [
    (
        "shell_output=false\n",
        "output=${1:-}\n",
    ),
    (
        'case "${1:-}" in\n'
        '  "")\n'
        "    ;;\n"
        "  --shell)\n"
        "    shell_output=true\n"
        "    ;;\n"
        "  *)\n"
        '    echo "Usage: hexciri-battery-status [--shell]" >&2\n'
        "    exit 2\n"
        "    ;;\n"
        "esac\n",
        'if (( $# > 1 )) || { (( $# == 1 )) && [[ $output != "--shell" && $output != "--json" ]]; }; then\n'
        '  echo "Usage: hexciri-battery-status [--shell|--json]" >&2\n'
        "  exit 2\n"
        "fi\n\n"
        'if [[ $output == "--json" ]]; then\n'
        "  # Keep UPower's labels and decimal point independent of the caller's locale.\n"
        "  export LC_ALL=C\n"
        "fi\n",
    ),
    (
        "while read -r candidate; do\n"
        "  [[ -n $candidate ]] || continue\n"
        '  candidate_info=$(upower -i "$candidate" 2>/dev/null) || continue\n'
        '  if grep -qE \'^\\s*power supply:\\s+yes\' <<<"$candidate_info"; then\n'
        "    battery=$candidate\n"
        "    battery_info=$candidate_info\n"
        "    break\n"
        "  fi\n"
        "done < <(upower -e 2>/dev/null | grep '/battery_')\n"
        "[[ -z $battery ]] && exit 0\n",
        'if ! devices=$(upower -e 2>/dev/null) && [[ $output == "--json" ]]; then\n'
        '  echo "Could not list UPower devices." >&2\n'
        "  exit 1\n"
        "fi\n"
        "read_failed=false\n"
        "while read -r candidate; do\n"
        "  [[ $candidate == */battery_* ]] || continue\n"
        '  if ! candidate_info=$(upower -i "$candidate" 2>/dev/null); then\n'
        "    read_failed=true\n"
        "    continue\n"
        "  fi\n"
        '  if grep -qE \'^\\s*power supply:\\s+yes\' <<<"$candidate_info"; then\n'
        '    if [[ $output == "--json" ]] && grep -qE \'^\\s*present:\\s+no\' <<<"$candidate_info"; then\n'
        "      continue\n"
        "    fi\n"
        "    battery=$candidate\n"
        "    battery_info=$candidate_info\n"
        "    break\n"
        '  elif [[ $output == "--json" ]] && ! grep -qE \'^\\s*power supply:\\s+no\' <<<"$candidate_info"; then\n'
        "    read_failed=true\n"
        "  fi\n"
        'done <<<"$devices"\n'
        "if [[ -z $battery ]]; then\n"
        '  if [[ $output == "--json" ]]; then\n'
        '    if [[ $read_failed == "true" ]]; then\n'
        '      echo "Could not read battery status from UPower." >&2\n'
        "      exit 1\n"
        "    fi\n"
        '    echo \'{"present":false,"percent":null,"state":null,"minutes":null,"watts":null,"health":null,"cycles":null,"limit":null}\'\n'
        "  fi\n"
        "  exit 0\n"
        "fi\n\n"
        'if [[ $output == "--json" ]]; then\n'
        "  # Drop unavailable readings before awk can turn them into a measured zero.\n"
        "  battery_info=$(awk '\n"
        '    $1 == "percentage:" && ($2 !~ /^[0-9]+([.][0-9]+)?%?$/ || $2 + 0 > 100) { next }\n'
        "    $1 ~ /^energy(-rate|-full|-full-design)?:$/ && $2 !~ /^-?[0-9]+([.][0-9]+)?([eE][+-]?[0-9]+)?$/ { next }\n"
        "    { print }\n"
        '  \' <<<"$battery_info")\n'
        "fi\n",
    ),
    (
        'upower_hours=$(awk \'/time to (empty|full)/ { print ($5 ~ /^minute/ ? $4 / 60 : $4); exit }\' <<<"$battery_info")\n',
        'upower_hours=$(awk -v output="$output" \'/time to (empty|full)/ {\n'
        '  if (output != "--json") {\n'
        "    print ($5 ~ /^minute/ ? $4 / 60 : $4)\n"
        "  } else if ($4 ~ /^[0-9]+([.][0-9]+)?$/) {\n"
        '    if ($5 ~ /^seconds?$/) printf "%.17g", $4 / 3600\n'
        '    else if ($5 ~ /^minutes?$/) printf "%.17g", $4 / 60\n'
        "    else if ($5 ~ /^hours?$/) print $4\n"
        "    else if ($5 ~ /^days?$/) print $4 * 24\n"
        "  }\n"
        "  exit\n"
        "}' <<<\"$battery_info\")\n",
    ),
    (
        'if [[ -z $sysfs_threshold_end && $upower_threshold_enabled != "no" ]]; then\n',
        'if [[ $output != "--json" && -z $sysfs_threshold_end && $upower_threshold_enabled != "no" ]]; then\n',
    ),
    (
        'time_remaining=$(format_duration "$minutes_remaining")\n',
        'if [[ $output != "--json" ]]; then\n'
        '  time_remaining=$(format_duration "$minutes_remaining")\n'
        "fi\n",
    ),
    (
        "if awk -v rate=\"${power_rate_raw:-0}\" 'BEGIN { if (rate < 0) rate = -rate; exit !(rate <= 0.2) }'; then\n",
        'if [[ $output != "--json" || -n $power_rate_raw ]] &&\n'
        "  awk -v rate=\"${power_rate_raw:-0}\" 'BEGIN { if (rate < 0) rate = -rate; exit !(rate <= 0.2) }'; then\n",
    ),
    (
        '  elif [[ $state == "fully-charged" ]] && (( percentage < 99 )); then\n',
        '  elif [[ $state == "fully-charged" && ( $output != "--json" || -n $percentage ) ]] && (( percentage < 99 )); then\n',
    ),
    (
        'if [[ $shell_output == "true" ]]; then\n'
        "  printf 'percentage\\t%s\\n' \"${percentage}%\"\n"
        '  if [[ $charge_holding == "true" ]]; then\n'
        "    printf 'state\\tholding\\n'\n"
        "  else\n"
        "    printf 'state\\t%s\\n' \"$state\"\n"
        "  fi\n"
        "  printf 'rate\\t%s\\n' \"${power_rate}W\"\n"
        "  printf 'size\\t%s\\n' \"${capacity}Wh\"\n"
        "  printf 'time\\t%s\\n' \"$time_remaining\"\n\n"
        '  health=$(compute_health "$energy_full" "$energy_full_design" "$upower_capacity")\n'
        "  if [[ -z $health ]]; then\n"
        '    sysfs_full=$(read_sysfs_number "$battery_path/energy_full" || read_sysfs_number "$battery_path/charge_full" || true)\n'
        '    sysfs_design=$(read_sysfs_number "$battery_path/energy_full_design" || read_sysfs_number "$battery_path/charge_full_design" || true)\n'
        '    health=$(compute_health "$sysfs_full" "$sysfs_design" "")\n'
        "  fi\n"
        "  [[ -n $health ]] && printf 'health\\t%s\\n' \"${health}%\"\n\n"
        '  cycles=""\n'
        '  [[ ! -r $battery_path/cycle_count ]] || cycles=$(<"$battery_path/cycle_count")\n'
        '  [[ -n $cycles ]] || cycles=$(cat "$power_supply_path"/BAT*/cycle_count 2>/dev/null | head -1)\n\n'
        "  [[ -n $cycles ]] && printf 'cycles\\t%s\\n' \"$cycles\"\n",
        "battery_full=false\n"
        'if [[ $state == "fully-charged" ]]; then\n'
        "  battery_full=true\n"
        'elif [[ $ac_online == "true" ]] && (( percentage >= 100 )); then\n'
        '  if [[ $state != "discharging" || $charge_idle == "true" ]]; then\n'
        "    battery_full=true\n"
        "  fi\n"
        "fi\n\n"
        'if [[ $output == "--shell" || $output == "--json" ]]; then\n'
        '  if [[ $charge_holding == "true" ]]; then\n'
        "    state=holding\n"
        '  elif [[ $output == "--json" && $battery_full == "true" ]]; then\n'
        "    state=fully-charged\n"
        "  fi\n\n"
        '  health=$(compute_health "$energy_full" "$energy_full_design" "$upower_capacity")\n'
        "  if [[ -z $health ]]; then\n"
        '    sysfs_full=$(read_sysfs_number "$battery_path/energy_full" || read_sysfs_number "$battery_path/charge_full" || true)\n'
        '    sysfs_design=$(read_sysfs_number "$battery_path/energy_full_design" || read_sysfs_number "$battery_path/charge_full_design" || true)\n'
        '    health=$(compute_health "$sysfs_full" "$sysfs_design" "")\n'
        "  fi\n\n"
        '  cycles=""\n'
        '  [[ ! -r $battery_path/cycle_count ]] || cycles=$(<"$battery_path/cycle_count")\n'
        '  if [[ -z $cycles && $output == "--shell" ]]; then\n'
        '    cycles=$(cat "$power_supply_path"/BAT*/cycle_count 2>/dev/null | head -1)\n'
        "  fi\n\n"
        '  if [[ $output == "--json" ]]; then\n'
        '    if [[ $state != "charging" && $state != "discharging" ]]; then\n'
        '      minutes_remaining=""\n'
        "    fi\n"
        '    jq -cn --arg percent "$percentage" --arg state "$state" --arg minutes "$minutes_remaining" \\\n'
        '      --arg watts "${power_rate_raw:+$power_rate}" --arg health "$health" --arg cycles "$cycles" --arg limit "$threshold_end" \'\n'
        "      def reading: (tonumber? | select(. >= 0)) // null;\n"
        "      {\n"
        "        present: true,\n"
        "        percent: ($percent | reading),\n"
        '        state: ($state | select(. != "" and . != "unknown") // null),\n'
        "        minutes: ($minutes | reading),\n"
        "        watts: ($watts | reading),\n"
        "        health: ($health | reading),\n"
        "        cycles: ($cycles | reading),\n"
        "        limit: ($limit | reading)\n"
        "      }'\n"
        "    exit\n"
        "  fi\n\n"
        "  printf 'percentage\\t%s\\n' \"${percentage}%\"\n"
        "  printf 'state\\t%s\\n' \"$state\"\n"
        "  printf 'rate\\t%s\\n' \"${power_rate}W\"\n"
        "  printf 'size\\t%s\\n' \"${capacity}Wh\"\n"
        "  printf 'time\\t%s\\n' \"$time_remaining\"\n"
        "  [[ -n $health ]] && printf 'health\\t%s\\n' \"${health}%\"\n"
        "  [[ -n $cycles ]] && printf 'cycles\\t%s\\n' \"$cycles\"\n",
    ),
    (
        "battery_full=false\n"
        'if [[ $state == "fully-charged" ]]; then\n'
        "  battery_full=true\n"
        'elif [[ $ac_online == "true" ]] && (( percentage >= 100 )); then\n'
        "  # A load bigger than the adapter drains a battery that still reads 100%.\n"
        '  if [[ $state != "discharging" || $charge_idle == "true" ]]; then\n'
        "    battery_full=true\n"
        "  fi\n"
        "fi\n\n",
        "",
    ),
]

for old, new in pairs:
    if raw.count(old) != 1:
        raise SystemExit(f"hexciri-battery-status: expected 1 match, got {raw.count(old)}:\n{old}")
    raw = raw.replace(old, new, 1)

p.write_text(raw, encoding="utf-8")
print("patched: bin/hexciri-battery-status (#26006)")
