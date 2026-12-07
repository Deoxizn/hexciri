#!/usr/bin/env bash
# Unit 100-lib32-nvidia-580xx-utils: lib32-nvidia-580xx-utils from the AUR on its own call, gated on the 580xx stack. (legacy patch 100).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-100}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying lib32-nvidia-580xx-utils from the AUR on its own call, gated on the 580xx stack (unit 100)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# The edited file must still parse.
bash -n "$FORK_OUT/bin/hexciri-install-gaming-gpu-lib32" || die "bash -n failed on patched hexciri-install-gaming-gpu-lib32"

printf 'lib32-nvidia-580xx-utils patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 100: lib32-nvidia-580xx-utils installs from the AUR on its own call, gated on the 580xx driver stack being installed"
