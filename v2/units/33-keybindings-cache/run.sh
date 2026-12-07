#!/usr/bin/env bash
# Unit 33-keybindings-cache: Invalidate keybindings menu cache on Lua config edits (PR #20136). (legacy patch 33).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-33}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Invalidate keybindings menu cache on Lua config edits (unit 33)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# The python block above writes through >>"$_patch_log", a separate open
# file description when _patch_log is /dev/stdout. If this script's stdout
# is a regular file, the shell's fd offset is still where it was before
# python ran, so the validation/info prints below would overwrite the
# start of python's output (observed in sim: the first patched: lines
# were clobbered by the trailing info line). Seek stdout to EOF first;
# a guarded no-op on terminals and pipes, where lseek fails.
python3 -c "import os
try:
    os.lseek(1, 0, os.SEEK_END)
except OSError:
    pass" 2>/dev/null || true

# Every edited file must still parse. Missing files were warned and
# skipped above, so only check the ones that exist.
for _f in hexciri-menu-keybindings; do
  if [ -f "$FORK_OUT/$_f" ]; then
    bash -n "$FORK_OUT/$_f" || die "bash -n failed on patched $_f"
  fi
done
unset _f
info "  keybindings-cache: cache key v23, Lua bind edits invalidate the keybindings menu cache"
