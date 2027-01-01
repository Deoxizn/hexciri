#!/usr/bin/env bash
# Unit 27-reclaim-workspaces: Reclaim workspaces left without a monitor (PR #20185). (legacy patch 27).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-27}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Reclaim workspaces left without a monitor (unit 27)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
info "  reclaim-workspaces: workspaces orphaned by an unplug are reclaimed to the focused monitor (PR #20185)"
if command -v luac >/dev/null 2>&1; then
  luac -p "$FORK_OUT/default/hypr/monitor-workspaces.lua" || unit_die "$UNIT_ID" "monitor-workspaces.lua syntax failed"
fi
grep -qF 'local function clear_pending_removal(name)' "$FORK_OUT/default/hypr/monitor-workspaces.lua" \
  || unit_die "$UNIT_ID" "monitor-workspaces.lua missing clear_pending_removal definition"
