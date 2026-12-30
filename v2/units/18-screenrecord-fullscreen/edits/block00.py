import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-capture-screenrecording"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''  local processed="${latest%.mp4}-processed.mp4"
  if ffmpeg "${args[@]}" "$processed" -loglevel quiet 2>/dev/null; then
    mv "$processed" "$latest"
  else
    rm -f "$processed"
  fi
'''
new = '''  # Reserve our own output beside the recording so a previous edit survives
  # both ffmpeg's -y and cleanup after a failed encode.
  local processed
  processed=$(mktemp -- "${latest%.mp4}-processed.XXXXXX.mp4") || return 1
  if ffmpeg "${args[@]}" "$processed" -loglevel quiet 2>/dev/null &&
    chmod --reference="$latest" "$processed" &&
    mv -T -- "$processed" "$latest"; then
    return 0
  fi
  rm -f -- "$processed"
  return 1
'''
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: screenrecording finalization preserves prior edits (#25497)")
elif "mktemp -- \"${latest%.mp4}-processed" in s:
    print("screenrecording finalization: already present, skipping")
else:
    sys.exit("ERROR: screenrecording finalize anchor not found")
