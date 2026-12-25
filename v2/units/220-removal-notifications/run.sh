#!/usr/bin/env bash
# Unit 220-removal-notifications: port of upstream PR #24576.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-220}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

CHANGED=0
step "Applying removal notifications (unit 220)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

for f in "$FORK_OUT/bin/hexciri-theme-remove" "$FORK_OUT/bin/hexciri-icons-remove" "$FORK_OUT/bin/hexciri-games-vibes-remove"; do
  [ -f "$f" ] || unit_die "$UNIT_ID" "$(basename $f) missing"
  bash -n "$f" || unit_die "$UNIT_ID" "bash -n failed on $f"
done

printf '  removal-notifications: %d edits applied\n' "$CHANGED"
unset _b