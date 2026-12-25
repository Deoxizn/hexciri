#!/usr/bin/env bash
# Unit 213-osd-progress-clamp: port of upstream PR #24350.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-213}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

CHANGED=0
step "Applying OSD progress clamp (unit 213)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# QML load check: brace balance on edited QML files.
for _q in "$FORK_OUT/shell/plugins/services/media/Service.qml" \
          "$FORK_OUT/shell/services/BrightnessKeys.qml" \
          "$FORK_OUT/shell/plugins/osd/Osd.qml"; do
  [ -f "$_q" ] || continue
  _open=$(tr -cd '{' < "$_q" | wc -c)
  _close=$(tr -cd '}' < "$_q" | wc -c)
  [ "$_open" = "$_close" ] || unit_die "$UNIT_ID" "unbalanced braces in $_q"
done

printf '  osd-progress-clamp: %d edits applied\n' "$CHANGED"
unset _b