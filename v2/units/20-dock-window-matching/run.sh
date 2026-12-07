#!/usr/bin/env bash
# Unit 20-dock-window-matching: Dock window matching: noAnim helper + bringForward. (legacy patch 20).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-20}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Dock window matching: noAnim helper + bringForward (unit 20)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited file. It is QML, not bash, so bash -n would fail
# on it by construction and is deliberately not used here. qmllint cannot
# resolve the qs.* imports outside the running shell, so it is warning-only.
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/dock/Dock.qml" || warn "qmllint reported issues on patched Dock.qml (warning-only)"
else
  warn "qmllint not found, skipping Dock.qml syntax check"
fi
info "  dock-window-matching: dock restores minimized windows in-process with no_anim unset (#20126 helper + #20344 bringForward)"
