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


edit('bin/hexciri-brightness-display',
     '    ;;\n  esac\ndone\n\n# Get the brightness of the passed display\nbacklight_brightness() {\n',
     '    ;;\n  esac\ndone\n\n# Parse raw value, percentage, and max raw from `brightnessctl -m` output.\nparse_brightnessctl_state() {\n  local line="${1%%$\'\\n\'*}" cur pct max\n  IFS=, read -r _ _ cur pct max <<<"$line"\n  pct=${pct%\\%}\n  [[ $pct =~ ^[0-9]+$ ]] || return 1\n  printf \'%s %s %s\\n\' "$cur" "$pct" "$max"\n}\n\n# Get the brightness of the passed display\nbacklight_brightness() {\n',
     'bin/hexciri-brightness-display hunk 1')

edit('bin/hexciri-brightness-display',
     '  # Current device highlighted\n  device="$(hexciri-hw-display)" || exit 1\n\n  # Current brightness percentage\n  current=$(backlight_brightness "$device") || exit 1\n\n  # Apply non-uniform step size: 1% steps if at or below 5%, otherwise set an\n  # absolute target percentage to avoid raw backlight rounding causing uneven OSD steps.\n  if [[ $step == "+5%" ]]; then\n    if (( current < 5 )); then\n      (( target = current + 1 ))\n',
     '  # Current device highlighted\n  device="$(hexciri-hw-display)" || exit 1\n\n  # Current brightness raw value, percentage, and raw maximum\n  state=$(backlight_state "$device") || exit 1\n  read -r before_raw current max_raw <<<"$state"\n\n  # Apply non-uniform step size: 1% steps if at or below 5%, otherwise set an\n  # absolute target percentage to avoid raw backlight rounding causing uneven OSD steps.\n  raw_step=$step\n  if [[ $step == "+5%" ]]; then\n    if (( current < 5 )); then\n      (( target = current + 1 ))\n',
     'bin/hexciri-brightness-display hunk 2')

edit('bin/hexciri-brightness-display',
     '\n    (( target < 0 )) && target=0\n    step="$target%"\n  fi\n\n  # Set brightness of the display device.\n',
     '\n    (( target < 0 )) && target=0\n    step="$target%"\n    # Keep a lit panel on and make progress when a percentage rounds back.\n    if [[ $before_raw =~ ^[0-9]+$ && $max_raw =~ ^[1-9][0-9]*$ ]]; then\n      raw_target=$(( (target * max_raw + 50) / 100 ))\n      if (( before_raw > 0 && raw_target == 0 )); then\n        step=1\n      elif (( target > 1 && raw_target >= before_raw && before_raw > 1 )); then\n        step=$(( before_raw - 1 ))\n      fi\n    fi\n  fi\n\n  # Set brightness of the display device.\n',
     'bin/hexciri-brightness-display hunk 3')

print("group D 151-battery-history: %d edits applied" % changed)
