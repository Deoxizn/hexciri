#!/usr/bin/env bash
# Unit 14-menu-typo-search: Typo-tolerant menu search (omarchy PR #19938). (legacy patch 14).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-14}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Typo-tolerant menu search (unit 14)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited files. They are JS/QML, not bash, so bash -n
# would fail on both by construction and is deliberately not used here.
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/menu/MenuModel.js" || die "node --check failed on patched MenuModel.js"
else
  warn "node not found, skipping MenuModel.js syntax check"
fi
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/menu/Menu.qml" || warn "qmllint reported issues on patched Menu.qml (missing Quickshell imports also trip it; see output above)"
else
  warn_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  menu-typo-search: fork shell menu now forgives typos on the second pass (PR #19938)"
