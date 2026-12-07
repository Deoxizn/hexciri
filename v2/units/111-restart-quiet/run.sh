#!/usr/bin/env bash
# Unit 111-restart-quiet: shell-restart success lines gated on HEXCIRI_VERBOSE (quiet update). (legacy patch 111).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-111}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying shell-restart success lines gated on HEXCIRI_VERBOSE (unit 111)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- Validation: patched restart file must still parse, reload + poll intact ---
bash -n "$FORK_OUT/bin/hexciri-update-restart" || die "bin/hexciri-update-restart fails bash -n after the quiet edit"
grep -q 'Hyprland config reloaded (hyprctl reload)' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the Hyprland reload line (placement verification would die)"
grep -q 'GlobalShortcuts registered' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the GlobalShortcuts line (placement verification would die)"
[ "$(grep -c 'Hyprland config reloaded (hyprctl reload)' "$FORK_OUT/bin/hexciri-update-restart")" = "1" ] || die "Hyprland reload line occurs more than once"
[ "$(grep -c 'GlobalShortcuts registered' "$FORK_OUT/bin/hexciri-update-restart")" = "1" ] || die "GlobalShortcuts line occurs more than once"
grep -q 'hexciri-restart-hyprctl && \[\[ ${HEXCIRI_VERBOSE:-0} == "1" \]\] && echo "Hyprland config reloaded (hyprctl reload)"' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the verbose gate on the reload line"
grep -q 'then \[\[ ${HEXCIRI_VERBOSE:-0} == "1" \]\] && echo "GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu"; else echo "GlobalShortcuts still missing' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the verbose gate on the GlobalShortcuts line"
grep -q 'hyprctl globalshortcuts' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the GlobalShortcuts poll"
grep -q 'hexciri-restart-shell || true' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the shell restart"
[ -x "$FORK_OUT/bin/hexciri-update-restart" ] || die "bin/hexciri-update-restart is not executable"

printf 'restart quiet patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 111: shell-restart success lines gated on HEXCIRI_VERBOSE (terminal stays quiet, reload + shortcuts still run)"
