import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


old = """  local new_scale="$(clean_scale "$requested_scale" "$width" "$height")"

  # A mirror has no layout position. Leave its saved settings for Extend.
  if jq -e '(.mirrorOf // "none") != "none"' <<<"$monitor_info" >/dev/null; then
    hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", scale = $new_scale })" >/dev/null || return 1
    audit_scale_change "$requested" "$active_monitor" "$current_scale" "$new_scale"
    return
  fi

  local mode="${width}x${height}@${refresh_rate}"

  hexciri-hyprland-monitor-persist "$active_monitor" "$new_scale"
"""
new = """  local new_scale="$(clean_scale "$requested_scale" "$width" "$height")"

  # A mirror has no layout position. Leave its saved settings for Extend.
  if jq -e '(.mirrorOf // "none") != "none"' <<<"$monitor_info" >/dev/null; then
    hyprctl eval "hl.monitor({ output = \\"$active_monitor\\", scale = $new_scale })" >/dev/null || return 1
    audit_scale_change "$requested" "$active_monitor" "$current_scale" "$new_scale"
    return
  fi

  local mode="${width}x${height}@${refresh_rate}"

  # Focus can move while the shortcut runs. Check the original connector
  # is still present before saving anything for it.
  local others
  if ! others=$(hyprctl monitors -j | jq -e --arg name "$active_monitor" 'select(any(.[]; .name == $name)) | length - 1'); then
    echo "No such monitor: $active_monitor" >&2
    exit 1
  fi

  hexciri-hyprland-monitor-persist "$active_monitor" "$new_scale"
"""
edit("bin/hexciri-hyprland-monitor-scaling", old, new, "monitor-scaling focus guard (PR #24345)")

print("monitor-scaling-focus: %d edits applied" % changed)
