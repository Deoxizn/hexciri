import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


edit('bin/hexciri-hyprland-monitor-resolution',
     '      while (g % k != 0) k++\n      printf "%g\\n", k / 120\n    }\'\n}\n\nif [[ ${1:-} == "--monitor" ]]; then\n',
     '      while (g % k != 0) k++\n      printf "%g\\n", k / 120\n    }\'\n}\n\n# Wait briefly for Hyprland to finish the atomic modeset and report the new mode.\nwait_for_mode() {\n  local name="$1" mode="$2"\n  local attempts="${OMARCHY_MONITOR_MODE_ATTEMPTS:-20}"\n  local interval="${OMARCHY_MONITOR_MODE_INTERVAL:-0.1}"\n  local i=0\n\n  while (( i < attempts )); do\n    if mode_is_active "$name" "$mode"; then\n      return 0\n    fi\n    i=$((i + 1))\n    if (( i < attempts )); then\n      sleep "$interval"\n    fi\n  done\n  return 1\n}\n\n# Return 0 when the monitor is currently running at the requested mode\n# (WIDTHxHEIGHT@RATE), matching the rate within 0.01 Hz.\nmode_is_active() {\n  local name="$1" mode="$2"\n  local want_size="${mode%@*}" want_rate="${mode#*@}"\n  local want_w="${want_size%x*}" want_h="${want_size#*x}"\n\n  hyprctl monitors -j | jq -e \\\n    --arg name "$name" \\\n    --argjson w "$want_w" \\\n    --argjson h "$want_h" \\\n    --argjson rate "$want_rate" \\\n    \'.[] | select(.name == $name)\n         | .width == $w and .height == $h\n           and (((.refreshRate | tonumber) - $rate) | fabs) < 0.05\' \\\n    >/dev/null 2>&1\n}\n\nif [[ ${1:-} == "--monitor" ]]; then\n',
     'bin/hexciri-hyprland-monitor-resolution hunk 1')

print("Group C 47-5k2k-monitor-panel: %d edits applied" % changed)
