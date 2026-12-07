#!/usr/bin/env bash
# Unit 161-deleted-worktree-shell: Stop a deleted worktree's shell on restart (PR #20895). (legacy patch 161).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-161}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Stop a deleted worktree's shell on restart (unit 161)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
grep -q 'omarchy_shell_pids' "$FORK_OUT/bin/hexciri-restart-shell" || die "restart-shell lost omarchy_shell_pids"
grep -q 'quickshell kill --pid' "$FORK_OUT/bin/hexciri-restart-shell" || die "restart-shell lost kill --pid"
if grep -q 'omarchy_shell_dirs' "$FORK_OUT/bin/hexciri-restart-shell"; then
  die "restart-shell still lists shells by dir"
fi
bash -n "$FORK_OUT/bin/hexciri-restart-shell" || die "hexciri-restart-shell fails bash -n"
printf 'deleted worktree shell patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 161: deleted worktree shells stopped on restart (tests skipped)"
