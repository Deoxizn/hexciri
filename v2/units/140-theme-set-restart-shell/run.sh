#!/usr/bin/env bash
# Unit 140-theme-set-restart-shell: Restart the shell after a theme change so the new theme's icons take effect. (legacy patch 140).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-140}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Restarting the shell after a theme change (patch 140)"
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
fi

if [ "$CHANGED" = "1" ]; then
  info "  theme-set: shell now restarts after a theme change so the new icons take effect (patch 140)"
else
  info "  theme-set: shell restart after a theme change already present, skipping"
fi
