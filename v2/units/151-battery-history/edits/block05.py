import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-brightness-display"
changed = 0


def edit(old, new, label):
    global changed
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
    print("patched: %s" % label)


edit('# Get the brightness of the passed display\nbacklight_brightness() {\n  brightnessctl -d "$1" -m 2>/dev/null | awk -F, \'{ gsub("%", "", $4); print $4; found=1 } END{ exit !found }\'\n}\n\n[[ -n $monitor ]] || monitor="$(hexciri-hyprland-monitor-focused 2>/dev/null || true)"\n',
     '# Get the brightness of the passed display\nbacklight_brightness() {\n  brightnessctl -d "$1" -m 2>/dev/null | awk -F, \'{ gsub("%", "", $4); print $4; found=1 } END{ exit !found }\'\n}\n\n# Raw value, percentage and raw maximum, for the step math.\nbacklight_state() {\n  local out\n  out=$(brightnessctl -d "$1" -m 2>/dev/null) || return 1\n  parse_brightnessctl_state "$out"\n}\n\n[[ -n $monitor ]] || monitor="$(hexciri-hyprland-monitor-focused 2>/dev/null || true)"\n',
     'coarse backlight hunk 1')

edit('  fi\n\n  # Set brightness of the display device.\n  brightnessctl -d "$device" set "$step" >/dev/null || exit 1\n\n  # Show the new brightness in OSD\n  if (( !no_osd )); then\n',
     '  fi\n\n  # Set brightness of the display device.\n  set_out=$(brightnessctl -d "$device" -m set "$step" 2>/dev/null) || exit 1\n\n  # On drivers with a small max_brightness (e.g. acpi_video0 at 15 or 30), a 1%\n  # step can round back to the same raw value and stall brightness-up. If the\n  # raw value did not increase, step one raw unit up.\n  if [[ $raw_step == "+5%" && $before_raw =~ ^[0-9]+$ ]] && (( current < 100 )) &&\n     { [[ ! $max_raw =~ ^[0-9]+$ ]] || (( before_raw < max_raw )); }; then\n    after_state=$(parse_brightnessctl_state "$set_out") || after_state=$(backlight_state "$device") || after_state=""\n    read -r after_raw _ _ <<<"$after_state"\n    if [[ $after_raw =~ ^[0-9]+$ ]] && (( after_raw <= before_raw )); then\n      set_out=$(brightnessctl -d "$device" -m set +1 2>/dev/null)\n    fi\n  fi\n\n  # Show the new brightness in OSD\n  if (( !no_osd )); then\n',
     'coarse backlight hunk 2')

print("coarse backlight: %d edits applied" % changed)
