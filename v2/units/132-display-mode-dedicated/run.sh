#!/usr/bin/env bash
# Unit 132-display-mode-dedicated: Display-mode toggle handles Dedicated mode (Switch to iGPU). (legacy patch 132).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-132}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Display-mode toggle handles Dedicated mode (unit 132)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- Validation: patched toggle must still parse, Dedicated handled, *) intact ---
bash -n "$FORK_OUT/bin/hexciri-device-gpu-hybrid" || die "bash -n failed on patched hexciri-device-gpu-hybrid"
grep -Fq '"Hybrid"|"Dedicated")' "$FORK_OUT/bin/hexciri-device-gpu-hybrid" || die "toggle lost the Dedicated case"
grep -Fq '# Patch 132: Dedicated mode also switches to iGPU' "$FORK_OUT/bin/hexciri-device-gpu-hybrid" || die "toggle lost the patch 132 marker"
grep -Fq 'echo "Hybrid GPU not found or in unknown mode."' "$FORK_OUT/bin/hexciri-device-gpu-hybrid" || die "toggle lost the unknown-mode error"
[ "$(grep -Fc '"Hybrid")' "$FORK_OUT/bin/hexciri-device-gpu-hybrid")" = "0" ] || die "toggle still carries a bare Hybrid-only case"

printf 'display-mode-dedicated patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 132: display-mode toggle now handles Dedicated mode (Switch to iGPU works from Dedicated)"
