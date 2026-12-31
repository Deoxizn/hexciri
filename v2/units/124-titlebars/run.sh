#!/usr/bin/env bash
# Unit 124-titlebars: 4.6 dock rework, titlebars half (titlebars on every window, app-icon-only titlebars, themed Hexciri icon; upstream #20529, #20726). (legacy patch 124).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-124}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying 4 (unit 124)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# #25166: theme.toml [windows.titlebar] and [windows.frame] reach hyprbars.
for _need in \
  'o.titlebar = {}' \
  'o.frame = {}' \
  'function o.frames()' \
  'paths.state_home .. "/hexciri/toggles/hypr/window-no-gaps.lua"'; do
  grep -Fq "$_need" "$FORK_OUT/default/hypr/helpers.lua" \
    || unit_die "$UNIT_ID" "helpers.lua missing #25166 marker: $_need"
done
unset _need
grep -Fq 'require("default.hypr.workspace-modes").titlebars()' "$FORK_OUT/default/hypr/hexciri.lua" \
  || unit_die "$UNIT_ID" "hexciri.lua does not apply theme titlebars after theme overrides"
for _need in \
  'function M.titlebars()' \
  'local titlebar = hl.get_config("plugin.hyprbars.bar_height") or 0' \
  'hl.config({ plugin = { hyprbars = o.titlebar } })' \
  'hl.config({ plugin = { hyprbars = o.frame } })' \
  'local shown = o.titlebar_buttons or' \
  '["hyprbars:no_frame"] = true'; do
  grep -Fq "$_need" "$FORK_OUT/default/hypr/workspace-modes.lua" \
    || unit_die "$UNIT_ID" "workspace-modes.lua missing #25166 marker: $_need"
done
unset _need
if grep -Fq 'TITLEBAR_HEIGHT' "$FORK_OUT/default/hypr/workspace-modes.lua"; then
  unit_die "$UNIT_ID" "workspace-modes.lua still pins the titlebar height"
fi
if grep -n 'omarchy' "$UNIT_DIR/edits/block07.py" | grep -v '^[0-9]*:# ' | grep -q .; then
  unit_die "$UNIT_ID" "omarchy reference leaked into #25166 edits"
fi
if command -v luac >/dev/null 2>&1; then
  for _lua in helpers.lua hexciri.lua workspace-modes.lua; do
    luac -p "$FORK_OUT/default/hypr/$_lua" \
      || unit_die "$UNIT_ID" "lua syntax check failed: default/hypr/$_lua"
  done
  unset _lua
fi
printf 'titlebars patch: %d file edits applied\n' "$CHANGED"
info "  patch 124: 4.6 dock rework, titlebars half (titlebars on every window, app-icon-only titlebars, themed Hexciri icon; upstream #20529, #20726)"
