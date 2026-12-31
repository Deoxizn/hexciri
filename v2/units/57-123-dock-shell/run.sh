#!/usr/bin/env bash
# Unit 57-123-dock-shell: Shell jemalloc follow-up + dock rework (legacy patches 57 + 123).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-57}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying shell jemalloc follow-up + dock rework (unit 57-123)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# bash syntax check on the edited launcher: a bad edit here would break
# the whole shell launch.
if [ -f "$FORK_OUT/bin/hexciri-launch-shell" ]; then
  bash -n "$FORK_OUT/bin/hexciri-launch-shell" || die "bash -n failed on bin/hexciri-launch-shell"
fi

_VALIDATE="$HEXCIRI_REPO_ROOT/v2/tests/workspace-layout-default-test.sh"
[ -f "$_VALIDATE" ] || unit_die "$UNIT_ID" "workspace-layout-default test missing: $_VALIDATE"
bash "$_VALIDATE" "$FORK_OUT" || unit_die "$UNIT_ID" "workspace-layout-default hardening test failed"
unset _VALIDATE

_FOLDER_VALIDATE="$HEXCIRI_REPO_ROOT/v2/tests/dock-folders-test.sh"
[ -f "$_FOLDER_VALIDATE" ] || unit_die "$UNIT_ID" "dock folders test missing: $_FOLDER_VALIDATE"
bash "$_FOLDER_VALIDATE" "$FORK_OUT" || unit_die "$UNIT_ID" "dock folders test failed"
unset _FOLDER_VALIDATE

# qmllint when present, warning only (missing Quickshell imports fail it
# even for valid files).
if command -v qmllint >/dev/null 2>&1; then
  for _q in "$FORK_OUT/shell/Commons/Util.qml" "$FORK_OUT/shell/plugins/dock/DockWindow.qml" "$FORK_OUT/shell/plugins/dock/Dock.qml"; do
    [ -f "$_q" ] && qmllint "$_q" 2>&1 | head -5 || warn "qmllint reported on $_q"
  done
else
  info_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi

printf 'shell jemalloc follow-up + dock rework patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 57+123: shell jemalloc tune + unmap idle dock (PR #20409) + dock rework (21 fork edits; merged: 57's dock guard also skips when 123's visible: window.present is present, so the pair is bare-probe idempotent)"
