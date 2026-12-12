#!/usr/bin/env bash
# Unit 26-watcher-reaping-style: Reap orphaned input watchers, batch Style queries, fix async races (upstream #19968). (legacy patch 26).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-26}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Reap orphaned input watchers, batch Style queries, fix async races (unit 26)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
if command -v qmllint >/dev/null 2>&1; then
  for _f in shell/Commons/InputDevices.qml shell/Commons/InputMethodState.qml shell/Commons/Style.qml shell/Commons/UntypedInput.qml shell/Ui/MultiSelect.qml shell/Ui/PanelSlider.qml shell/services/AppLibrary.qml shell/services/BackgroundSwitch.qml; do
    if [ -f "$FORK_OUT/$_f" ]; then
      qmllint "$FORK_OUT/$_f" || warn "qmllint reported issues on patched $_f (warning only)"
    fi
  done
  unset _f
else
  warn_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  watcher-reaping-style: orphaned input watchers reaped, Style hyprctl batched, per-refresh MultiSelect processes"
