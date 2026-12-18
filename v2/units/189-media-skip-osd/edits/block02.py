import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-audio-output-volume"

# Upstream #23647, reworked for this fork: its mute-toggle branch only
# toggled and the shared tail decided the icon from a second readback, so a
# failed toggle still drew the muted icon. The mute path now owns its display:
# it shows the failure OSD and exits 1 on any failed write or readback, and the
# shared tail stays for the volume actions.
EDITS = [
    ("""volume_muted() {
  [[ $(LC_ALL=C pactl get-sink-mute "$sink" 2>/dev/null) == *yes ]]
}
""",
     """volume_muted() {
  [[ $(LC_ALL=C pactl get-sink-mute "$sink" 2>/dev/null) == *yes ]]
}

# A failed mute must say so, not draw the muted icon with a level.
mute_failed() {
  hexciri-osd -i dialog-warning -m "Could not change mute"
  exit 1
}
"""),
    ("""  pactl set-sink-mute "$sink" toggle
elif [[ $action =~ ^([+-])([0-9]+)$ ]]; then
""",
     """  pactl set-sink-mute "$sink" toggle || mute_failed
  mute=$(LC_ALL=C pactl get-sink-mute "$sink") || mute_failed
  case $mute in
    "Mute: yes" | "Mute: no") ;;
    *) mute_failed ;;
  esac
  percent=$(volume_percent)
  [[ -n $percent ]] || mute_failed
  if [[ $mute == "Mute: yes" ]] || ((percent == 0)); then
    icon="volume-muted"
  else
    icon="volume-high"
  fi
  hexciri-osd -i "$icon" -p "$percent"
  exit 0
elif [[ $action =~ ^([+-])([0-9]+)$ ]]; then
"""),
]

with open(fp) as f:
    s = f.read()
changed = 0
for old, new in EDITS:
    if old not in s and new in s:
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): mute OSD" % (fp, s.count(old)), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
with open(fp, "w") as f:
    f.write(s)
print("mute failure OSD: %d edits applied" % changed)
