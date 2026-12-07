#!/usr/bin/env bash
# Unit 100-144-hybrid-gpu-lib32: Hybrid GPU lib32 split + fallback (legacy patches 100 + 144).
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
step "Applying hybrid GPU lib32 split + fallback (unit 100-144)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# The edited files must still parse.
bash -n "$FORK_OUT/bin/hexciri-install-gaming-gpu-lib32" || die "bash -n failed on patched hexciri-install-gaming-gpu-lib32"
bash -n "$FORK_OUT/bin/hexciri-launch-battlenet" || die "bash -n failed on patched hexciri-launch-battlenet"
python3 -c "import json; json.load(open('$FORK_OUT/default/i18n/en/cli.json'))" || die "cli.json no longer parses as JSON after the gpu keys edit"
grep -q 'gpu.integratedActive' "$FORK_OUT/default/i18n/en/cli.json" || die "cli.json lost gpu.integratedActive"
grep -q 'Switch to Hybrid GPU in Trigger > Hardware' "$FORK_OUT/default/i18n/en/cli.json" || die "cli.json hint does not name the fork's Switch to Hybrid GPU row"

printf 'hybrid-gpu lib32 patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 100+144: lib32-nvidia-580xx-utils on its own AUR call + nvidia-prime + installed-driver lib32 fallback + Integrated-mode hints (upstream #20588; merged: 144's lib32 rewrites are folded into 100's split, so the pair is bare-probe idempotent)"
