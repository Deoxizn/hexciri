#!/usr/bin/env bash
# Unit 12-battlenet: install-gaming-battlenet also installs its Battle.net icon. (legacy patch 12).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-12}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
BATTLENET_BIN="$FORK_OUT/bin/hexciri-install-gaming-battlenet"
BATTLENET_ICON="$FORK_OUT/applications/icons/Battle.net.png"
if [ ! -f "$BATTLENET_BIN" ]; then
  warn "hexciri-install-gaming-battlenet not in fork, skipping Battle.net icon patch"
  exit 0
fi
if [ ! -f "$BATTLENET_ICON" ]; then
  warn "applications/icons/Battle.net.png not in fork, install-gaming-battlenet installs without its icon"
  exit 0
fi
CHANGED=0
step "Applying install-gaming-battlenet also installs its Battle (unit 12)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$BATTLENET_BIN" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
