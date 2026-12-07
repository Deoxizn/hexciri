#!/usr/bin/env bash
# Unit 152-lid-open: Lid-open wake+lock (upstream #21163). (legacy patch 152).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-152}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Lid-open wake+lock (unit 152)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
grep -q 'hexciri-system-lid-open' "$FORK_OUT/default/hypr/bindings/utilities.lua" || die "utilities.lua lost the lid-open binds"
if grep -q 'hexciri-hyprland-monitor-clamshell' "$FORK_OUT/default/hypr/bindings/utilities.lua"; then
  die "utilities.lua still binds lid-open to monitor-clamshell"
fi
grep -q 'function wake()' "$FORK_OUT/shell/plugins/lock/Service.qml" || die "lock Service.qml lost the wake IPC"
grep -q 'function runWake(delayMs)' "$FORK_OUT/shell/plugins/lock/Service.qml" || die "lock Service.qml lost runWake(delayMs)"
bash -n "$FORK_OUT/bin/hexciri-system-lid-open" || die "hexciri-system-lid-open fails bash -n"
info "  patch 152: lid-open wake+lock (new bin, lock wake IPC; shell whitelist hunk skipped, no fork target)"
