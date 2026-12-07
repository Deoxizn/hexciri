#!/usr/bin/env bash
# Unit 29-font-set-escaping: Font-set escaping for special-character font names (PR #19969 slice). (legacy patch 29).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-29}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Font-set escaping for special-character font names (unit 29)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Every edited file must still parse. Missing files were warned and
# skipped above, so only check the ones that exist.
if [ -f "$FORK_OUT/bin/hexciri-font-set" ]; then
  bash -n "$FORK_OUT/bin/hexciri-font-set" || die "bash -n failed on patched hexciri-font-set"
fi
info "  font-set-escaping: font names with & < > \" ' / \\ no longer break terminal configs or fontconfig (#19969)"
