#!/usr/bin/env python3
"""Unit 204 block09: Upstream #26147 — skip unnecessary codec probes when listing webcams."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-capture-webcam-list"
raw = p.read_text(encoding="utf-8")
sentinel = "known_codec()"
if sentinel in raw:
    print("bin/hexciri-capture-webcam-list: already patched (#26147), skipping")
    raise SystemExit(0)

old = """capture_capable() {
  local device="$1\""""
new = """# Some platforms expose a dozen memory-to-memory nodes just for codecs and
# scalers. Ask udev about the platform devices together. Leave USB, virtual
# devices, and missing records to the live query.
sys=${HEXCIRI_SYS_ROOT:-/sys}
v4l=${HEXCIRI_V4L_CLASS_PATH:-$sys/class/video4linux}
declare -A codecs=()
platform_nodes=()
for node in "$v4l"/video*; do
  [[ -e $node ]] || continue
  [[ $node/device/subsystem -ef $sys/bus/platform ]] && platform_nodes+=("$node")
done

# A camera can take a codec's device number between discovery and the scan.
known_codec() {
  local device="$1"
  [[ -n ${codecs[$device]:-} && $v4l/${device##*/} -ef ${codecs[$device]} ]]
}

# A camera can also arrive while udev answers. Recheck the current nodes
# before skipping the live list entirely.
only_codecs() {
  local node
  for node in "$v4l"/video*; do
    [[ -e $node ]] || continue
    known_codec "/dev/${node##*/}" || return 1
  done
  return 0
}

if (( ${#platform_nodes[@]} )) && info=$(udevadm info --json=short "${platform_nodes[@]}" 2>/dev/null); then
  while IFS= read -r path; do
    node=$v4l/${path##*/}
    [[ $node -ef $sys$path && $node/device/subsystem -ef $sys/bus/platform ]] || continue
    codecs["/dev/${path##*/}"]=$sys$path
  done < <(jq -sr '
    .[] | select((.ID_V4L_CAPABILITIES // "") | contains(":video_m2m:") and (contains(":capture:") | not))
    | .DEVPATH // empty
  ' <<<"$info" 2>/dev/null)
  only_codecs && exit 0
fi

capture_capable() {
  local device="$1"

  known_codec "$device" && return 1"""

if raw.count(old) != 1:
    raise SystemExit(f"bin/hexciri-capture-webcam-list: expected 1 match, got {raw.count(old)}")
p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: bin/hexciri-capture-webcam-list (#26147)")
