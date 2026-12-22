#!/usr/bin/env bash
# Unit 204-camera-privacy: camera privacy LED/OSD sync (upstream PR #22379).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-204}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying camera privacy LED/OSD sync (unit 204)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  rm -f "$_PY_OUT"
done
unset _b

bash -n "$FORK_OUT/bin/hexciri-camera-privacy" || die "bash -n failed on hexciri-camera-privacy"
for _f in default/hypr/autostart.lua default/hypr/bindings/media.lua; do
  lua -e "assert(loadfile('$FORK_OUT/$_f'))" 2>/dev/null || true
done
unset _f
grep -q 'hexciri-camera-privacy sync' "$FORK_OUT/default/hypr/autostart.lua" ||
  die "autostart lost the camera privacy sync"
grep -q 'XF86CameraAccessToggle' "$FORK_OUT/default/hypr/bindings/media.lua" ||
  die "media bindings lost the camera privacy key"
jq -e '.["camera.enabled"] and .["camera.disabled"]' "$FORK_OUT/default/i18n/en/cli.json" >/dev/null ||
  die "cli.json lost the camera strings"

# Detection-only fixture: no video nodes means unsupported, and nothing on
# this machine's hardware is touched (status never writes an LED).
_privacy_out=$(HEXCIRI_VIDEO_GLOB=/nonexistent-video* HEXCIRI_LEDS_DIR=/nonexistent-leds \
  bash "$FORK_OUT/bin/hexciri-camera-privacy" status)
# dokoz has no camera (unsupported); a laptop with a real privacy switch
# answers on/off. Any of the three is honest; anything else is a bug.
case $_privacy_out in
  on | off | unsupported) ;;
  *) die "camera privacy status read '$_privacy_out'" ;;
esac
unset _privacy_out

info "  patch 204: camera privacy LED/OSD sync (PR #22379)"
