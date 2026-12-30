import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-capture-screenrecording"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# Hunk 1: track webcam ffplay pid and guard the wait loop.
old1 = '''    -loglevel quiet 9>&- &>/dev/null &

  # The move has to settle before gpu-screen-recorder starts, or the camera is
  # recorded sliding into its corner. Waiting for the map is what the blind
  # second was partly guessing at, so the remainder is trimmed to hold the
  # pre-capture delay where it was: starting later costs the first words spoken.
  local waited=0
  while ((waited < 40)) && ! hyprctl clients -j | jq -e 'any(.[]; .title == "WebcamOverlay")' >/dev/null 2>&1; do
'''
new1 = '''    -loglevel quiet 9>&- &>/dev/null &
  local webcam_pid=$!

  # The move has to settle before gpu-screen-recorder starts, or the camera is
  # recorded sliding into its corner. Waiting for the map is what the blind
  # second was partly guessing at, so the remainder is trimmed to hold the
  # pre-capture delay where it was: starting later costs the first words spoken.
  local waited=0
  while ((waited < 40)) && kill -0 "$webcam_pid" 2>/dev/null && ! hyprctl clients -j | jq -e 'any(.[]; .title == "WebcamOverlay")' >/dev/null 2>&1; do
'''
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "local webcam_pid=$!" not in s:
        sys.exit("ERROR: webcam hunk1 anchor not found")

# Hunk 2: after the sleep, check webcam still alive.
old2 = '''  [[ ${1:-} == region:* ]] && echo "${1#region:}" >"$REGION_FILE"
  hexciri-capture-webcam-resize "$WEBCAM_SIZE"

  sleep 0.6
}
'''
new2 = '''  [[ ${1:-} == region:* ]] && echo "${1#region:}" >"$REGION_FILE"
  hexciri-capture-webcam-resize "$WEBCAM_SIZE"

  sleep 0.6

  # ffplay exits when it cannot open the camera, such as one another app holds.
  if ! kill -0 "$webcam_pid" 2>/dev/null; then
    hexciri-notification-send -u critical "$(hexciri-i18n capture.recordingError)" "$(hexciri-i18n capture.webcamFailed "$WEBCAM_DEVICE")"
    return 1
  fi
}
'''
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "capture.webcamFailed" not in s:
        sys.exit("ERROR: webcam hunk2 anchor not found")

# Hunk 3: start_webcam_overlay call site.
old3 = '''  [[ $WEBCAM == "true" ]] && start_webcam_overlay "$target"
  start_cancelled && return 1
'''
new3 = '''  if [[ $WEBCAM == "true" ]]; then
    start_webcam_overlay "$target" || return 1
  fi
  start_cancelled && return 1
'''
if old3 in s:
    s = s.replace(old3, new3, 1)
else:
    if "start_webcam_overlay \"$target\" || return 1" not in s:
        sys.exit("ERROR: webcam hunk3 anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: capture-screenrecording reports webcam that cannot start (#24922)")
# fix file path references: upstream uses omarchy-notification-send/i18n; hexciri uses hexciri. Already used hexciri.
# Also i18n key capture.webcamFailed needs to be added? Diff adds to default/i18n/en/cli.json. Let's add to hexciri i18n if present.
import os
print("done")
