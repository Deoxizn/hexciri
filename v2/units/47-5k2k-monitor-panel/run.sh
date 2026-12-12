#!/usr/bin/env bash
# Unit 47-5k2k-monitor-panel: 5K2K monitor label + queued text-size steps. (legacy patch 47).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-47}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying 5K2K monitor label + queued text-size steps (unit 47)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited files. Model.js is JS (node --check applies);
# Panel.qml is QML (qmllint when present, warning only). bash -n would
# fail on both by construction and is deliberately not used here.
node --check "$FORK_OUT/shell/plugins/panels/monitor/Model.js" || die "node --check failed on patched Model.js"
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/panels/monitor/Panel.qml" || warn "qmllint reported issues on patched Panel.qml (missing Quickshell imports also trip it; see output above)"
else
  warn_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  5k2k-monitor-panel: 5120x2160 labeled 5K2K, rapid text-size steps queue instead of dropping (PRs #20026, #20143)"
