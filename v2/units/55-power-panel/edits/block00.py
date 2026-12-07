import sys

fork = sys.argv[1]
target = fork + "/bin/hexciri-battery-status"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    """Replace old (exactly once) with new; skip if already applied."""
    if new == "":
        if old not in text:
            print("%s: already present, skipping" % label)
            return text, 0
    elif new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


REPLACEMENTS = [
    ('\nshell_output=false\npower_supply_path="${HEXCIRI_POWER_SUPPLY_PATH:-/sys/class/power_supply}"\n\ncase "${1:-}" in\n  "")',
     '\nshell_output=false\npower_supply_path="${HEXCIRI_POWER_SUPPLY_PATH:-/sys/class/power_supply}"\nsleep_run_dir="${HEXCIRI_SLEEP_RUN_DIR:-/run/hexciri}"\nbattery_state_dir="${HEXCIRI_BATTERY_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/battery}"\n\ncase "${1:-}" in\n  "")',
     'battery-status: sleep run/state dirs'),
    ('capacity=$(awk \'/energy-full:/ { printf "%d", $2; exit }\' <<<"$battery_info")\nenergy=$(awk \'/^ *energy:/ { print $2; exit }\' <<<"$battery_info")\nenergy_full=$(awk \'/energy-full:/ { print $2; exit }\' <<<"$battery_info")\nupower_hours=$(awk \'/time to (empty|full)/ { print ($5 ~ /^minute/ ? $4 / 60 : $4); exit }\' <<<"$battery_info")\npower_rate_raw=$(awk \'/energy-rate/ { print $2; exit }\' <<<"$battery_info")\nnative_path=$(awk \'/native-path/ { print $2; exit }\' <<<"$battery_info")',
     'capacity=$(awk \'/energy-full:/ { printf "%d", $2; exit }\' <<<"$battery_info")\nenergy=$(awk \'/^ *energy:/ { print $2; exit }\' <<<"$battery_info")\nenergy_full=$(awk \'/energy-full:/ { print $2; exit }\' <<<"$battery_info")\nenergy_full_design=$(awk \'/energy-full-design:/ { print $2; exit }\' <<<"$battery_info")\nupower_capacity=$(awk \'/^ *capacity:/ { gsub(/%/, "", $2); print $2; exit }\' <<<"$battery_info")\nupower_hours=$(awk \'/time to (empty|full)/ { print ($5 ~ /^minute/ ? $4 / 60 : $4); exit }\' <<<"$battery_info")\npower_rate_raw=$(awk \'/energy-rate/ { print $2; exit }\' <<<"$battery_info")\nnative_path=$(awk \'/native-path/ { print $2; exit }\' <<<"$battery_info")',
     'battery-status: design energy + UPower capacity'),
    ('  print rounded\n}\')\nstate=$(awk \'/state/ { print $2; exit }\' <<<"$battery_info")\nthreshold_start=$(awk \'/charge-start-threshold:/ { gsub(/%/, "", $2); print int($2); exit }\' <<<"$battery_info")\nthreshold_end=$(awk \'/charge-end-threshold:/ { gsub(/%/, "", $2); print int($2); exit }\' <<<"$battery_info")\n\n# Read the thresholds from the battery UPower resolved rather than a BAT* glob,\n# which misses every battery with another name.\n[[ -n $threshold_end || ! -r $battery_path/charge_control_end_threshold ]] || threshold_end=$(<"$battery_path/charge_control_end_threshold")\n[[ -n $threshold_start || ! -r $battery_path/charge_control_start_threshold ]] || threshold_start=$(<"$battery_path/charge_control_start_threshold")\n# The time to full counts to this battery\'s own limit, never another one\'s.\ncharge_limit=${threshold_end:-100}\n[[ -n $threshold_end ]] || threshold_end=$(cat "$power_supply_path"/BAT*/charge_control_end_threshold 2>/dev/null | head -1)\n[[ -n $threshold_start ]] || threshold_start=$(cat "$power_supply_path"/BAT*/charge_control_start_threshold 2>/dev/null | head -1)\n\n# Time left is the energy left over the draw shown beside it, so the two always\n# agree; charging counts up to the charge limit. UPower\'s own estimate averages',
     '  print rounded\n}\')\nstate=$(awk \'/state/ { print $2; exit }\' <<<"$battery_info")\nupower_threshold_start=$(awk \'/charge-start-threshold:/ { gsub(/%/, "", $2); print int($2); exit }\' <<<"$battery_info")\nupower_threshold_end=$(awk \'/charge-end-threshold:/ { gsub(/%/, "", $2); print int($2); exit }\' <<<"$battery_info")\nupower_threshold_enabled=$(awk \'/charge-threshold-enabled:/ { print tolower($2); exit }\' <<<"$battery_info")\nupower_threshold_supported=$(awk \'/charge-threshold-supported:/ { print tolower($2); exit }\' <<<"$battery_info")\n\nsysfs_threshold_end=$(read_sysfs_number "$battery_path/charge_control_end_threshold" || true)\nsysfs_threshold_start=$(read_sysfs_number "$battery_path/charge_control_start_threshold" || true)\n\n# Sysfs charge_control_end_threshold is the kernel\'s ground truth: UPower 1.91+\n# prints hwdb defaults (e.g. 75/80%) in `upower -i` even when ChargeThresholdEnabled\n# is false and sysfs is at 100%. Only fall back to UPower\'s thresholds when no\n# sysfs file exists (e.g. firmware-only conservation mode or test stubs).\nthreshold_start=""\nthreshold_end=""\nif [[ -n $sysfs_threshold_end ]]; then\n  if (( sysfs_threshold_end > 0 && sysfs_threshold_end < 100 )); then\n    threshold_end=$sysfs_threshold_end\n    if [[ -n $sysfs_threshold_start ]] && (( sysfs_threshold_start > 0 && sysfs_threshold_start < threshold_end )); then\n      threshold_start=$sysfs_threshold_start\n    fi\n  fi\nelif [[ $upower_threshold_enabled != "no" ]]; then\n  if [[ -n $upower_threshold_end ]] && (( upower_threshold_end > 0 && upower_threshold_end < 100 )); then\n    threshold_end=$upower_threshold_end\n    threshold_start=$upower_threshold_start\n  fi\nfi\n\n# The time to full counts to this battery\'s own limit, never another one\'s.\ncharge_limit=${threshold_end:-100}\nif [[ -z $sysfs_threshold_end && $upower_threshold_enabled != "no" ]]; then\n  if [[ -z $threshold_end ]]; then\n    fallback_end=$(cat "$power_supply_path"/BAT*/charge_control_end_threshold 2>/dev/null | head -1)\n    if [[ $fallback_end =~ ^[0-9]+$ ]] && (( fallback_end > 0 && fallback_end < 100 )); then\n      threshold_end=$fallback_end\n    fi\n  fi\n  if [[ -z $threshold_start && -n $threshold_end ]]; then\n    threshold_start=$(cat "$power_supply_path"/BAT*/charge_control_start_threshold 2>/dev/null | head -1)\n  fi\nfi\n\n# Time left is the energy left over the draw shown beside it, so the two always\n# agree; charging counts up to the charge limit. UPower\'s own estimate averages',
     'battery-status: sysfs-grounded thresholds (hwdb fix)'),
    ('  fi\nfi\n\nif [[ $shell_output == "true" ]]; then\n  printf \'percentage\\t%s\\n\' "${percentage}%"\n  if [[ $charge_holding == "true" ]]; then',
     '  fi\nfi\n\n# Battery health percentage (full vs design capacity, clamped to 1..100%).\ncompute_health() {\n  local full=$1 design=$2 cap=$3\n  awk -v full="$full" -v design="$design" -v cap="$cap" \'BEGIN {\n    pct = -1\n    if (full + 0 > 0 && design + 0 > 0) {\n      pct = (full / design) * 100\n    } else if (cap + 0 > 0) {\n      pct = cap + 0\n    }\n    if (pct <= 0) exit\n    if (pct > 100) pct = 100\n    printf "%d", int(pct + 0.5)\n  }\'\n}\n\nif [[ $shell_output == "true" ]]; then\n  printf \'percentage\\t%s\\n\' "${percentage}%"\n  if [[ $charge_holding == "true" ]]; then',
     'battery-status: compute_health helper'),
    ('  printf \'size\\t%s\\n\' "${capacity}Wh"\n  printf \'time\\t%s\\n\' "$time_remaining"\n\n  cycles=""\n  [[ ! -r $battery_path/cycle_count ]] || cycles=$(<"$battery_path/cycle_count")\n  [[ -n $cycles ]] || cycles=$(cat "$power_supply_path"/BAT*/cycle_count 2>/dev/null | head -1)',
     '  printf \'size\\t%s\\n\' "${capacity}Wh"\n  printf \'time\\t%s\\n\' "$time_remaining"\n\n  health=$(compute_health "$energy_full" "$energy_full_design" "$upower_capacity")\n  if [[ -z $health ]]; then\n    sysfs_full=$(read_sysfs_number "$battery_path/energy_full" || read_sysfs_number "$battery_path/charge_full" || true)\n    sysfs_design=$(read_sysfs_number "$battery_path/energy_full_design" || read_sysfs_number "$battery_path/charge_full_design" || true)\n    health=$(compute_health "$sysfs_full" "$sysfs_design" "")\n  fi\n  [[ -n $health ]] && printf \'health\\t%s\\n\' "${health}%"\n\n  cycles=""\n  [[ ! -r $battery_path/cycle_count ]] || cycles=$(<"$battery_path/cycle_count")\n  [[ -n $cycles ]] || cycles=$(cat "$power_supply_path"/BAT*/cycle_count 2>/dev/null | head -1)',
     'battery-status: health output'),
    ('    fi\n  fi\n\n  exit 0\nfi\n',
     '    fi\n  fi\n\n  # Charge limit control metadata for the power panel.\n  limit_supported=0\n  if [[ $upower_threshold_supported == "yes" || -r $battery_path/charge_control_end_threshold ]]; then\n    limit_supported=1\n  fi\n  printf \'limit_supported\\t%s\\n\' "$limit_supported"\n\n  if (( limit_supported == 1 )); then\n    limit_mode="threshold"\n    if [[ $upower_threshold_supported == "yes" && ! -r $battery_path/charge_control_end_threshold && -z $upower_threshold_end ]]; then\n      limit_mode="firmware"\n    fi\n\n    limit_state="off"\n    if [[ $upower_threshold_enabled == "yes" ]] || { [[ -n $threshold_end ]] && (( threshold_end < 100 )); }; then\n      limit_state="on"\n    elif [[ $limit_mode == "firmware" ]] && command -v busctl >/dev/null 2>&1; then\n      if [[ $(busctl get-property org.freedesktop.UPower "$battery" org.freedesktop.UPower.Device ChargeThresholdEnabled 2>/dev/null || true) == "b true" ]]; then\n        limit_state="on"\n      elif [[ -f $battery_state_dir/top-up-once ]]; then\n        limit_state="once"\n      fi\n    elif [[ -f $battery_state_dir/top-up-once ]]; then\n      limit_state="once"\n    fi\n\n    limit_end=$upower_threshold_end\n    [[ -n $limit_end ]] || limit_end=$threshold_end\n    if [[ -z $limit_end && $limit_mode == "threshold" ]]; then\n      limit_end=80\n    fi\n\n    printf \'limit_state\\t%s\\n\' "$limit_state"\n    printf \'limit_mode\\t%s\\n\' "$limit_mode"\n    [[ -n $limit_end ]] && printf \'limit_end\\t%s\\n\' "$limit_end"\n    [[ -n $upower_threshold_start ]] && printf \'limit_start\\t%s\\n\' "$upower_threshold_start"\n  fi\n\n  # Last sleep drain telemetry written by /usr/lib/systemd/system-sleep/hexciri-sleep-stats.\n  last_sleep_file="$sleep_run_dir/last-sleep"\n  if [[ -r $last_sleep_file ]]; then\n    s_mode="" s_dur="" s_ac="0" s_dpct="" s_pct_hr="" s_w="" s_s0ix=""\n    while IFS=$\'\\t\' read -r key val; do\n      case "$key" in\n        mode) s_mode=$val ;;\n        duration_s) s_dur=$val ;;\n        ac_plugged) s_ac=$val ;;\n        delta_pct) s_dpct=$val ;;\n        drain_pct_hr) s_pct_hr=$val ;;\n        drain_w) s_w=$val ;;\n        s0ix_pct) s_s0ix=$val ;;\n      esac\n    done <"$last_sleep_file"\n\n    if [[ $s_ac == "0" && $s_dur =~ ^[0-9]+$ ]] && (( s_dur >= 300 )); then\n      s_minutes=$(( (s_dur + 30) / 60 ))\n      s_formatted=$(format_duration "$s_minutes")\n      if [[ -n $s_formatted ]]; then\n        printf \'sleep_duration\\t%s\\n\' "$s_formatted"\n        [[ -n $s_dpct ]] && printf \'sleep_drain_pct\\t%s%%\\n\' "$s_dpct"\n        [[ -n $s_pct_hr ]] && printf \'sleep_drain_pct_hr\\t%s%%/h\\n\' "$s_pct_hr"\n        [[ -n $s_w ]] && printf \'sleep_drain_w\\t%sW\\n\' "$s_w"\n        [[ -n $s_s0ix ]] && printf \'sleep_s0ix\\t%s%%\\n\' "$s_s0ix"\n        [[ -n $s_mode ]] && printf \'sleep_mode\\t%s\\n\' "$s_mode"\n      fi\n    fi\n  fi\n\n  exit 0\nfi\n',
     'battery-status: limit metadata + sleep drain output'),
]

try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

applied = 0
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
if 'compute_health' not in text:
    _die("marker missing after edit: compute_health")
if 'limit_supported' not in text:
    _die("marker missing after edit: limit_supported")
if 'sleep_drain_pct_hr' not in text:
    _die("marker missing after edit: sleep_drain_pct_hr")
if 'energy_full_design' not in text:
    _die("marker missing after edit: energy_full_design")

with open(target, "w", encoding="utf-8") as f:
    f.write(text)

if applied:
    print("patched: %s (%d edits)" % (target, applied))
else:
    print("no changes: %s already patched" % target)
