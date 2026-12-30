import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hyprland-monitor-scaling"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# Remove local monitor_info from set_scale (it's now passed in).
old1 = '''  local requested_scale="$1"
  local requested="${2:-$requested_scale}"
  local monitor_info="$(target_monitor_info)"
  local active_monitor="$(echo "$monitor_info" | jq -r '.name')"
'''
new1 = '''  local requested_scale="$1"
  local requested="${2:-$requested_scale}"
  local monitor_info="${MONITOR_INFO:-$(target_monitor_info)}"
  local active_monitor="$(echo "$monitor_info" | jq -r '.name')"
'''
# Actually upstream removes the target_monitor_info call and uses global monitor_info.
# Simpler: keep target_monitor_info but guard. We'll do the upstream approach:
old1 = '''  local requested_scale="$1"
  local requested="${2:-$requested_scale}"
  local monitor_info="$(target_monitor_info)"
  local active_monitor="$(echo "$monitor_info" | jq -r '.name')"
'''
new1 = '''  local requested_scale="$1"
  local requested="${2:-$requested_scale}"
  local monitor_info="$monitor_info"
  local active_monitor="$(echo "$monitor_info" | jq -r '.name')"
'''
# That won't work because monitor_info not in scope. Use the actual upstream: monitor_info is global set earlier.
# Revert: upstream's set_scale uses monitor_info from outer scope (no local). Remove the local line.
old1 = '''  local requested_scale="$1"
  local requested="${2:-$requested_scale}"
  local monitor_info="$(target_monitor_info)"
  local active_monitor="$(echo "$monitor_info" | jq -r '.name')"
'''
new1 = '''  local requested_scale="$1"
  local requested="${2:-$requested_scale}"
  local active_monitor="$(echo "$monitor_info" | jq -r '.name')"
'''
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    # maybe already uses global
    if "local active_monitor" not in s:
        sys.exit("ERROR: set_scale anchor not found")

# Replace the main guard block.
old2 = '''if [[ ${1:-} != "-h" && ${1:-} != "--help" ]] && ! target_monitor_info >/dev/null; then
  echo "No such monitor: ${MONITOR_NAME:-focused}" >&2
  exit 1
fi
'''
new2 = '''if [[ ${1:-} != "-h" && ${1:-} != "--help" ]]; then
  if ! monitor_info=$(target_monitor_info); then
    echo "No such monitor: ${MONITOR_NAME:-focused}" >&2
    exit 1
  fi

  # An enabled monitor can have no mode during hotplug. Use the same
  # geometry for this check, stepping through presets and applying the scale.
  if [[ -n ${1:-} ]] && ! jq -e '.width > 0 and .height > 0' <<<"$monitor_info" >/dev/null; then
    echo "No active mode for monitor: ${MONITOR_NAME:-focused}" >&2
    exit 1
  fi
fi
'''
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "No active mode for monitor" not in s:
        sys.exit("ERROR: monitor-scaling guard anchor not found")

# case "" 
old3 = '''"")
  target_monitor_info | jq -r '.scale' | normalize_scale
  ;;'''
new3 = '''"")
  jq -r '.scale' <<<"$monitor_info" | normalize_scale
  ;;'''
if old3 in s:
    s = s.replace(old3, new3, 1)

# up
old4 = '''up)
  monitor_info=$(target_monitor_info)
  set_scale "$(echo "$monitor_info" | jq -r '.scale' | scale_from_current next \\
    "$(echo "$monitor_info" | jq -r '.width')" "$(echo "$monitor_info" | jq -r '.height')")" "up"
  ;;'''
new4 = '''up)
  set_scale "$(echo "$monitor_info" | jq -r '.scale' | scale_from_current next \\
    "$(echo "$monitor_info" | jq -r '.width')" "$(echo "$monitor_info" | jq -r '.height')")" "up"
  ;;'''
if old4 in s:
    s = s.replace(old4, new4, 1)

# down
old5 = '''down)
  monitor_info=$(target_monitor_info)
  set_scale "$(echo "$monitor_info" | jq -r '.scale' | scale_from_current previous \\
    "$(echo "$monitor_info" | jq -r '.width')" "$(echo "$monitor_info" | jq -r '.height')")" "down"
  ;;'''
new5 = '''down)
  set_scale "$(echo "$monitor_info" | jq -r '.scale' | scale_from_current previous \\
    "$(echo "$monitor_info" | jq -r '.width')" "$(echo "$monitor_info" | jq -r '.height')")" "down"
  ;;'''
if old5 in s:
    s = s.replace(old5, new5, 1)

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: monitor-scaling rejects changes without active mode (#25650)")
