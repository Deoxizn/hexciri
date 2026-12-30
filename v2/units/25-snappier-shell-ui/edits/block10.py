import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-bg-set"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''if [[ ! -f $BACKGROUND ]]; then
  echo "File does not exist: $BACKGROUND" >&2
  exit 1
fi

# A theme switch repoints the background too, so the two take turns.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/hexciri-theme-set.lock"
'''
new = '''if [[ ! -f $BACKGROUND ]]; then
  echo "File does not exist: $BACKGROUND" >&2
  exit 1
fi

# A background must actually decode as an image or video, whatever its name
# claims; probe the containers `file` may misclassify as well.
MIME_TYPE=$(file -b --mime-type "$BACKGROUND")
BACKGROUND_VALID=false
if [[ $MIME_TYPE == "image/svg+xml" ]]; then
  /usr/bin/python3 -I -c 'import sys, xml.etree.ElementTree as ET; root = ET.parse(sys.argv[1]).getroot(); sys.exit(0 if root.tag in ("svg", "{http://www.w3.org/2000/svg}svg") else 1)' "$BACKGROUND" >/dev/null 2>&1 && BACKGROUND_VALID=true
else
  if [[ $MIME_TYPE == image/* ]]; then
    magick identify -quiet "$BACKGROUND[0]" >/dev/null 2>&1 && BACKGROUND_VALID=true
  fi
  if [[ $BACKGROUND_VALID == false ]] &&
    ffmpeg -v error -i "$BACKGROUND" -map 0:V:0 -frames:v 1 -f null - >/dev/null 2>&1; then
    BACKGROUND_VALID=true
  fi
fi

if [[ $BACKGROUND_VALID == false ]]; then
  echo "Not an image or video file: $BACKGROUND" >&2
  exit 1
fi

# A theme switch repoints the background too, so the two take turns.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/hexciri-theme-set.lock"
'''
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: theme-bg-set validates backgrounds before setting (#24901)")
elif "BACKGROUND_VALID=false" in s:
    print("theme-bg-set validation: already present, skipping")
else:
    sys.exit("ERROR: theme-bg-set anchor not found")
