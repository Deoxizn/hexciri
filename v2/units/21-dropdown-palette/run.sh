#!/usr/bin/env bash
# Unit 21-dropdown-palette: Reset partial shell palettes on reload and select clicked dropdown rows (PR #20353). (legacy patch 21).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-21}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Reset partial shell palettes on reload and select clicked dropdown rows (unit 21)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited files. They are QML, not bash, so bash -n
# would fail on all three by construction and is deliberately not used here.
if command -v qmllint >/dev/null 2>&1; then
  for _f in shell/Commons/Color.qml shell/Ui/Dropdown.qml shell/Ui/SearchableDropdown.qml shell/shell.qml shell/plugins/background/Background.qml shell/services/BackgroundIntro.qml; do
    qmllint "$FORK_OUT/$_f" || warn "qmllint reported issues on patched $_f (missing Quickshell imports also trip it; see output above)"
  done
else
  info_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  dropdown-palette: clicked dropdown rows select themselves and partial palettes reset on reload (PR #20353)"
