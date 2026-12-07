#!/usr/bin/env bash
# Unit 103-icons-sync-strata-hp: Icons-sync Strata + HP fixes: hicolor shadow-link, Hidden/NoDisplay absolute-path repoint, HP Scan missing-icon fallback (patches 103 + 104 folded). (legacy patch 103).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-103}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
export PY_COUNT_FILE="$(mktemp)"
CHANGED=0
step "Applying Icons-sync Strata + HP fixes: hicolor shadow-link, Hidden/NoDisplay absolute-path repoint, HP Scan missing-icon fallback (unit 103)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
rm -f "$PY_COUNT_FILE"

printf 'icons-sync strata-hp patch: %d file edits applied\n' "$CHANGED"
bash -n "$FORK_OUT/bin/hexciri-icons-sync" || die "bash -n failed on patched hexciri-icons-sync"
info "  icons-sync strata-hp: hicolor real-file shadow-link (Strata) + absolute-path repoint for Hidden/NoDisplay entries (HP Scan) + themed HP logo for a missing-icon HP Scan entry (patch 103, 104 folded in)"
