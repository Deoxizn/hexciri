#!/usr/bin/env bash
# Unit 156-super-p-removal: Remove Super+P as the default pseudo window hotkey (upstream #20771). (legacy patch 156).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-156}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Remove Super+P as the default pseudo window hotkey (unit 156)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
if grep -q 'SUPER + P' "$FORK_OUT/default/hypr/bindings/tiling.lua"; then
  die "tiling.lua still binds Super+P"
fi
if grep -q 'Pseudo window' "$FORK_OUT/default/i18n/en/keybindings.json"; then
  die "keybindings.json still lists Pseudo window"
fi
python3 -c "import json; json.load(open('$FORK_OUT/default/i18n/en/keybindings.json'))" || die "keybindings.json does not parse after the removal"
grep -q 'hexciri-hyprland-window-cycle' "$FORK_OUT/default/hypr/bindings/tiling.lua" || die "tiling.lua lost monocle window cycle bind"
printf 'super-p removal patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 156: Super+P pseudo bind removed (manual skipped)"
