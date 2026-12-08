#!/usr/bin/env bash
# Unit 184-theme-set-applied-state: theme-set records the applied theme
# state after every apply, so the installer's theme step can skip theme-set
# when nothing changed (no shell restart on an unchanged theme).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-184}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Recording the applied theme state in theme-set (patch 184)"
_TS="$FORK_OUT/bin/hexciri-theme-set"
if [ ! -f "$_TS" ]; then
  warn "  $_TS not in fork output, skipping (partial sim tree)"
else
  _PY_OUT="$(mktemp)"
  python3 "$UNIT_DIR/edits/block00.py" "$_TS" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/block00.py failed"; }
  _PY_TEXT="$(cat "$_PY_OUT")"
  cat "$_PY_OUT"
  rm -f "$_PY_OUT"
  case "$_PY_TEXT" in
    *patched:*) CHANGED=1 ;;
    *already\ present*) CHANGED=0 ;;
  esac
  bash -n "$_TS" || unit_die "$UNIT_ID" "bin/hexciri-theme-set fails bash -n after the applied-state edit"
  grep -q 'hexciri-theme-applied-state write "$THEME_NAME"' "$_TS" || unit_die "$UNIT_ID" "theme-set lost the applied-state write call"
  [ "$(grep -c 'Hexciri (patch 184): record the applied theme state' "$_TS")" = "1" ] || unit_die "$UNIT_ID" "applied-state marker occurs more than once in theme-set"
fi

if [ "$CHANGED" = "1" ]; then
  info "  theme-set: applied theme state now recorded after a theme change (patch 184)"
else
  info "  theme-set: applied theme state recording already present, skipping"
fi
