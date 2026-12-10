#!/usr/bin/env bash
# Unit 188-update-pause-wkd-sync: pause archlinux-keyring-wkd-sync during
# updates (upstream PR #21719, update half only).
#
# The wkd-sync timer can fire mid-transaction and break package trust
# ("unknown trust for every package", unrecoverable across retries). It
# is paused before the keyring and package steps and resumed only if it
# was active beforehand; an in-flight oneshot run is waited out, never
# killed mid-write. The keyring half of that PR (stray pubring.kbx
# repair) is deliberately not ported: unit 08 wholly rewrites
# hexciri-update-keyring with no Hexciri signing key.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-188}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Pausing archlinux-keyring-wkd-sync during updates (unit 188)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
info "  patch 188: archlinux-keyring-wkd-sync paused during updates (resumed only if it was active)"
