#!/usr/bin/env bash
# Unit 189-media-skip-osd: media skip OSD follows the player through
# quick skips in a row and waits for the skipped player to play again
# (upstream #21837 and #21832, one unit: both commits touch the same
# two files, and #21837's diff is written against #21832's output).
#
# #21832: a browser has one MPRIS player for all its tabs. While a skip
# is landing, the player can report a paused tab's title, which the OSD
# took for the next track. The OSD now waits for the skipped player to
# play again before showing. Chromium single-player behavior applies to
# Brave Origin (Hexciri's browser) just as it does to Chrome.
# #21837: a skip pressed while an earlier one is still landing reads the
# player mid-skip, so the OSD kept the earlier one's snapshot. The OSD
# now shows the track a skip lands on, then keeps following the player
# for a while, landing on the last track of a quick-skip burst. The
# 120 ms poll is replaced by the player's own title/artist/playing
# signals, read once a metadata burst settles (40 ms settle timer
# inside a 1200 ms follow window).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-189}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying media skip OSD follow-through (unit 189)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
[ -f "$FORK_OUT/shell/Commons/OsdState.qml" ] || die "OsdState.qml missing from fork output"
[ -f "$FORK_OUT/shell/Ui/OsdCard.qml" ] || die "OsdCard.qml missing from fork output"
grep -q 'Commons.OsdState' "$FORK_OUT/shell/plugins/osd/Osd.qml" || die "Osd.qml lost shared OsdState"
if grep -qE 'iconMetrics|widestIconMetrics|valueMetrics|messageMetrics' "$FORK_OUT/shell/plugins/osd/Osd.qml"; then
  die "Osd.qml still references moved card TextMetrics"
fi
grep -q 'singleton OsdState 1.0 OsdState.qml' "$FORK_OUT/shell/Commons/qmldir" || die "Commons/qmldir lost OsdState"
bash -n "$FORK_OUT/bin/hexciri-audio-output-switch" || die "hexciri-audio-output-switch fails bash -n"
info "  patch 189: media skip OSD follows the player, waits for the skipped player to play again (#21837, #21832)"
