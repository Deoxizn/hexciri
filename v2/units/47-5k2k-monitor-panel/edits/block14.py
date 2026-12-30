import sys

root = sys.argv[1]

# --- resolution ---
fp = root + "/bin/hexciri-hyprland-monitor-resolution"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = '  monitor_info=$(hyprctl monitors -j | jq -e -c --arg name "$monitor_name" \'.[] | select(.name == $name)\')\n'
new1 = '  monitor_info=$(hyprctl monitors all -j | jq -e -c --arg name "$monitor_name" \'.[] | select(.name == $name and .disabled != true)\')\n'
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "hyprctl monitors all -j" not in s:
        sys.exit("ERROR: resolution monitor_info anchor not found")

# insert mirror check after old_size assignment
old2 = 'old_size=$(jq -r \'"\\(.width)x\\(.height)"\' <<<"$monitor_info")\nscale=$(clean_scale "$old_scale" "${size%x*}" "${size#*x}")\n'
new2 = ('old_size=$(jq -r \'"\\(.width)x\\(.height)"\' <<<"$monitor_info")\n'
        'scale=$(clean_scale "$old_scale" "${size%x*}" "${size#*x}")\n'
        '\n'
        '# A mirror has no layout position. Leave its saved settings for Extend.\n'
        'if jq -e \'(.mirrorOf // "none") != "none"\' <<<"$monitor_info" >/dev/null; then\n'
        '  hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", mode = \\"$mode\\", scale = $scale })" >/dev/null\n'
        '  exit\n'
        'fi\n')
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if 'mirrorOf // "none"' not in s:
        sys.exit("ERROR: resolution mirror anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: monitor-resolution handles mirrors (#25712)")

# --- rotate ---
fp = root + "/bin/hexciri-hyprland-monitor-rotate"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old3 = '  monitor_info=$(hyprctl monitors -j | jq -e -c --arg name "$monitor_name" \'.[] | select(.name == $name)\')\n'
new3 = '  monitor_info=$(hyprctl monitors all -j | jq -e -c --arg name "$monitor_name" \'.[] | select(.name == $name and .disabled != true)\')\n'
if old3 in s:
    s = s.replace(old3, new3, 1)
else:
    if "hyprctl monitors all -j" not in s:
        sys.exit("ERROR: rotate monitor_info anchor not found")

# insert mirror check before scale= assignment
old4 = 'scale=$(jq -r \'.scale\' <<<"$monitor_info")\n'
new4 = ('# A mirror has no layout position. Leave its saved settings for Extend.\n'
        'if jq -e \'(.mirrorOf // "none") != "none"\' <<<"$monitor_info" >/dev/null; then\n'
        '  hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", transform = $transform })" >/dev/null\n'
        '  exit\n'
        'fi\n'
        '\n'
        'scale=$(jq -r \'.scale\' <<<"$monitor_info")\n')
if old4 in s:
    s = s.replace(old4, new4, 1)
else:
    if 'transform = $transform' not in s:
        sys.exit("ERROR: rotate mirror anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: monitor-rotate handles mirrors (#25712)")

# --- scaling ---
fp = root + "/bin/hexciri-hyprland-monitor-scaling"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old5 = '''  if [[ -n $MONITOR_NAME ]]; then
    hyprctl monitors -j | jq -e -c --arg name "$MONITOR_NAME" '.[] | select(.name == $name)'
  else
    hyprctl monitors -j | jq -e -c '.[] | select(.focused == true)'
  fi
'''
new5 = '''  if [[ -n $MONITOR_NAME ]]; then
    hyprctl monitors all -j | jq -e -c --arg name "$MONITOR_NAME" '.[] | select(.name == $name and .disabled != true)'
  else
    hyprctl monitors -j | jq -e -c '.[] | select(.focused == true)'
  fi
'''
if old5 in s:
    s = s.replace(old5, new5, 1)
else:
    if "hyprctl monitors all -j" not in s:
        sys.exit("ERROR: scaling target_monitor_info anchor not found")

# insert mirror check in set_scale after new_scale assignment
old6 = '''  local new_scale="$(clean_scale "$requested_scale" "$width" "$height")"

  local mode="${width}x${height}@${refresh_rate}"'''
new6 = '''  local new_scale="$(clean_scale "$requested_scale" "$width" "$height")"

  # A mirror has no layout position. Leave its saved settings for Extend.
  if jq -e '(.mirrorOf // "none") != "none"' <<<"$monitor_info" >/dev/null; then
    hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", scale = $new_scale })" >/dev/null || return 1
    audit_scale_change "$requested" "$active_monitor" "$current_scale" "$new_scale"
    return
  fi

  local mode="${width}x${height}@${refresh_rate}"'''
if old6 in s:
    s = s.replace(old6, new6, 1)
else:
    if 'mirrorOf // "none"' not in s:
        sys.exit("ERROR: scaling mirror anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: monitor resolution/rotate/scaling handle mirrors (#25712)")
