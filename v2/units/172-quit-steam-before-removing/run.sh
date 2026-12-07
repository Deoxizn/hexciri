#!/usr/bin/env bash
# Unit 172-quit-steam-before-removing: Quit Steam before removing it (PR #21309). (legacy patch 172).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-172}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Quit Steam before removing it (unit 172)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
bash -n "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "bash -n failed on hexciri-remove-gaming-steam"
grep -q "steam_procs='steam|steamwebhelper'" "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the Steam process list"
grep -q 'pkill -KILL' "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the SIGKILL fallback"
grep -q 'steam_dirs=' "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the XDG-aware dirs"
grep -q 'XDG_DATA_HOME/Steam' "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the XDG_DATA_HOME dir"
grep -q 'hexciri-pkg-drop steam' "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the pkg-drop call"
if grep -q 'rm -rf \\' "$FORK_OUT/bin/hexciri-remove-gaming-steam"; then
  die "remove-gaming-steam still has the old rm -rf block"
fi
printf 'quit Steam before removing patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 172: quit Steam before removing it (upstream #21309; SIGTERM then SIGKILL, XDG-aware dirs)"
