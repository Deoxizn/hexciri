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


edit('  [[ -n $monitor ]] && ! monitor_is_internal && monitor_may_have_ddc\n}\n\n# A platform whose display driver registers no DDC channel says so in its\n# displays.conf (see docs/file-layout.md): there a probe finds only unrelated\n# I2C buses, slowly, so only a connector with a ddc node is probed. Everywhere\n',
     '  [[ -n $monitor ]] && ! monitor_is_internal && monitor_may_have_ddc\n}\n\n# Hyprland monitor names are DRM connector names, so a backlight on the monitor\'s\n# connected external connector is its own. Another card can expose a connector\n# with the same name; when more than one is connected, neither is used. Internal\n# panels stay on hexciri-hw-display: GPU drivers can register an eDP backlight\n# that doesn\'t drive the panel.\nconnector_backlight() {\n  local status connector="" subsystem\n\n  [[ -n $monitor ]] && ! monitor_is_internal || return 1\n\n  for status in "${HEXCIRI_DRM_PATH:-/sys/class/drm}"/card*-"$monitor"/status; do\n    [[ -e $status ]] || continue\n    if [[ $(<"$status") == "connected" ]]; then\n      [[ -z $connector ]] || return 1\n      connector="${status%/status}"\n    fi\n  done\n\n  [[ -n $connector ]] || return 1\n\n  for subsystem in "$connector"/*/subsystem; do\n    if [[ $(readlink "$subsystem") == */class/backlight ]]; then\n      subsystem="${subsystem%/subsystem}"\n      printf \'%s\\n\' "${subsystem##*/}"\n      return 0\n    fi\n  done\n\n  return 1\n}\n\n# A platform whose display driver registers no DDC channel says so in its\n# displays.conf (see docs/file-layout.md): there a probe finds only unrelated\n# I2C buses, slowly, so only a connector with a ddc node is probed. Everywhere\n',
     'brightness routing hunk 1')

edit('}\n\nif (( $# == 0 )); then\n  if use_apple_display; then\n    hexciri-brightness-display-apple\n    exit\n  elif use_ddc_display; then\n    hexciri-brightness-display-ddc "$monitor"\n    exit\n  elif ! use_backlight_display; then\n    exit 1\n  fi\n\n  device="$(hexciri-hw-display)" || exit 1\n  backlight_brightness "$device"\n  exit\nfi\n',
     '}\n\nif (( $# == 0 )); then\n  connector_device="$(connector_backlight)"\n\nif use_apple_display; then\n    hexciri-brightness-display-apple\n    exit\n  elif use_ddc_display && [[ -z $connector_device ]]; then\n    hexciri-brightness-display-ddc "$monitor"\n    exit\n  elif ! use_backlight_display; then\n    exit 1\n  fi\n\n  device="${connector_device:-$(hexciri-hw-display)}" || exit 1\n  backlight_brightness "$device"\n  exit\nfi\n',
     'brightness routing hunk 2')

edit('  else\n    hexciri-brightness-display-apple "$step"\n  fi\nelif use_ddc_display; then\n  brightness="$(hexciri-brightness-display-ddc "$monitor" "$step")" || exit 1\n  (( no_osd )) || hexciri-osd -i brightness -p "$brightness"\nelif ! use_backlight_display; then\n  exit 1\nelse\n  # Current device highlighted\n  device="$(hexciri-hw-display)" || exit 1\n\n  # Current brightness raw value, percentage, and raw maximum\n  state=$(backlight_state "$device") || exit 1\n',
     '  else\n    hexciri-brightness-display-apple "$step"\n  fi\nelif use_ddc_display && [[ -z $connector_device ]]; then\n  brightness="$(hexciri-brightness-display-ddc "$monitor" "$step")" || exit 1\n  (( no_osd )) || hexciri-osd -i brightness -p "$brightness"\nelif ! use_backlight_display; then\n  exit 1\nelse\n  # Current device highlighted\n  device="${connector_device:-$(hexciri-hw-display)}" || exit 1\n\n  # Current brightness raw value, percentage, and raw maximum\n  state=$(backlight_state "$device") || exit 1\n',
     'brightness routing hunk 3')

print("connector brightness routing: %d edits applied" % changed)
