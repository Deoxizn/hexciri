#!/usr/bin/env bash
# Unit 54-firmware-exit2: fwupdmgr exit 2 is no updates, not a failure (Devi). (legacy patch 54).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-54}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying fwupdmgr exit 2 is no updates, not a failure (unit 54)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# bash syntax check on the edited script: a bad edit here would break the
# whole Update > Firmware menu row.
bash -n "$FORK_OUT/bin/hexciri-update-firmware" || die "bash -n failed on bin/hexciri-update-firmware"

printf 'firmware exit-2 patch: %d firmware updater edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 54: fwupdmgr exit 2 (no updates) no longer reports failure"
