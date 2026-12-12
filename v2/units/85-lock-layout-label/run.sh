#!/usr/bin/env bash
# Unit 85-lock-layout-label: Lock screen shows the active keyboard layout under the password field (upstream PR #20347). (legacy patch 85).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-85}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Lock screen shows the active keyboard layout under the password field (unit 85)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- 4. The edited files must still parse ---
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/lock/KeyboardLayoutModel.js" || die "KeyboardLayoutModel.js fails node --check after the patch"
else
  warn "node not found, skipping KeyboardLayoutModel.js syntax check"
fi
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/lock/LockView.qml" || warn "qmllint reported issues on patched LockView.qml (missing Quickshell imports also trip it; see output above)"
  qmllint "$FORK_OUT/shell/plugins/lock/Service.qml" || warn "qmllint reported issues on patched Service.qml (missing Quickshell imports also trip it; see output above)"
else
  info_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi

printf 'lock layout label patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 85: lock screen shows the active keyboard layout under the password field (PR #20347)"
