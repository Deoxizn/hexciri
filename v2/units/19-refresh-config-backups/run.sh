#!/usr/bin/env bash
# Unit 19-refresh-config-backups: Preserve user backups across config refreshes (PR #20342). (legacy patch 19).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-19}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Preserve user backups across config refreshes (unit 19)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited file. It is shell script, so bash -n applies.
# Guarded: a tree without the file warns and skips above (partial sim
# trees), and must exit 0 rather than die here on the missing file.
if [[ -f "$FORK_OUT/bin/hexciri-refresh-config" ]]; then
  bash -n "$FORK_OUT/bin/hexciri-refresh-config" || die "bash -n failed on patched hexciri-refresh-config"
fi
info "  refresh-config-backups: refreshes no longer clobber same-second backups (PR #20342)"
