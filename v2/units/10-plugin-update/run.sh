#!/usr/bin/env bash
# Unit 10-plugin-update: hexciri-plugin-update pulls the checked-out branch, not origin HEAD (nyx-safe). (legacy patch 10).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-10}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
PLUGIN_UPDATE_BIN="$FORK_OUT/bin/hexciri-plugin-update"
if [ -f "$PLUGIN_UPDATE_BIN" ]; then
CHANGED=0
step "Applying hexciri-plugin-update pulls the checked-out branch, not origin HEAD (unit 10)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$PLUGIN_UPDATE_BIN" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
  bash -n "$PLUGIN_UPDATE_BIN" || die "bash -n failed on patched $PLUGIN_UPDATE_BIN"
  info "  plugin-update: pulls the checked-out branch, not origin HEAD (Nyxiri nyx plugins update from nyx)"
else
  warn "  plugin-update: bin/hexciri-plugin-update not in fork output, Nyxiri plugins will update from main until it is patched"
fi
