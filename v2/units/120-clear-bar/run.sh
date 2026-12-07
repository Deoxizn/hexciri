#!/usr/bin/env bash
# Unit 120-clear-bar: Clear-bar cluster (upstream #20536, #20591, #20624, #20654, #20671, #20904, #21089). (legacy patch 120).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-120}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Clear-bar cluster (unit 120)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# No numeric summary: the 12th legacy block (EdgeMist.qml) is mirrored
# from files/ by the runner before run.sh, so its "patched: created"
# line is already in the fork log and CHANGED here counts only the 11
# anchor edits.
info "  patch 120: clear-bar cluster (clear at startup, mist on low-contrast + speckle, Quake console fill, bar.background defaults none; upstream #20536, #20591, #20624, #20654, #20671, #20904, #21089)"
