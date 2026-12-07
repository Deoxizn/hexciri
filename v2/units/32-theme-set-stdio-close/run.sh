#!/usr/bin/env bash
# Unit 32-theme-set-stdio-close: Close stdio on theme-set snapshot cleanup (upstream PR #20133). (legacy patch 32).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-32}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Close stdio on theme-set snapshot cleanup (unit 32)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
_THEME_SET_RESOLVED="$(realpath "$FORK_OUT/bin/hexciri-theme-set" 2>/dev/null || true)"
if [ -n "$_THEME_SET_RESOLVED" ] && [ -f "$_THEME_SET_RESOLVED" ]; then
  bash -n "$_THEME_SET_RESOLVED" || die "bash -n failed on patched hexciri-theme-set"
fi
unset _THEME_SET_RESOLVED
info "  theme-set-stdio-close: background snapshot cleanup no longer holds theme-set callers for 3s (#20133)"
