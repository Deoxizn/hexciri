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


# Upstream #23598: a rejected backlight write must reach the caller, and an
# unreadable level must not reach the OSD.
edit('  brightnessctl -d "$device" set "$step" >/dev/null\n',
     '  brightnessctl -d "$device" set "$step" >/dev/null || exit 1\n',
     "brightness-display reports a rejected write")

edit('  (( no_osd )) || hexciri-osd -i brightness -p "$(backlight_brightness "$device")"\n',
     '''  if (( !no_osd )); then
    new_percent=$(backlight_brightness "$device") || exit 1
    hexciri-osd -i brightness -p "$new_percent"
  fi
''',
     "brightness-display shows only a readable level")

print("brightness display failures: %d edits applied" % changed)
