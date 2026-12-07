#!/usr/bin/env bash
# Unit 135-all-configs-confirm: Confirm guard before resetting all configs. (legacy patch 135).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-135}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Confirm guard before resetting all configs (unit 135)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- Validation ---
bash -n "$FORK_OUT/bin/hexciri-reinstall-configs" || die "bash -n failed on patched hexciri-reinstall-configs"
bash -n "$FORK_OUT/bin/hexciri-reinstall" || die "bash -n failed on patched hexciri-reinstall"
grep -Fq '# Patch 135: confirm before resetting all configs' "$FORK_OUT/bin/hexciri-reinstall-configs" || die "reinstall-configs lost the patch 135 marker"
grep -Fq 'gum confirm "Reset ALL Hexciri configs to shipped defaults? Your config changes will be overwritten."' "$FORK_OUT/bin/hexciri-reinstall-configs" || die "reinstall-configs lost the confirm prompt"
grep -Fq 'HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1 hexciri-reinstall-configs' "$FORK_OUT/bin/hexciri-reinstall" || die "reinstall lost the confirm skip"
grep -Fq 'gum confirm "Are you sure you want to reinstall and lose config changes?"' "$FORK_OUT/bin/hexciri-reinstall" || die "reinstall lost its own confirm"

printf 'all-configs-confirm patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 135: All-configs now confirms before resetting (reinstall keeps its single confirm)"
