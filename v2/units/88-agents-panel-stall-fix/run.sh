#!/usr/bin/env bash
# Unit 88-agents-panel-stall-fix: Agents panel stall fix (updatedAt strip, deferred refresh, lazy AddView; upstream PR #20401). (legacy patch 88).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-88}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Agents panel stall fix (unit 88)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- 4. The edited files must still parse ---
for _f in bin/hexciri-agent bin/hexciri-default-agent bin/hexciri-agent-account-add bin/hexciri-agent-account-remove; do
  if [ -f "$FORK_OUT/$_f" ]; then
    bash -n "$FORK_OUT/$_f" || die "bash -n failed on patched $_f"
  fi
done
unset _f
if [ -f "$FORK_OUT/shell/plugins/agents/collectors.py" ]; then
  python3 -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1])' \
    "$FORK_OUT/shell/plugins/agents/collectors.py" || die "python syntax check failed on patched collectors.py"
fi
if [ -f "$FORK_OUT/bin/hexciri-agent-usage-agy" ]; then
  python3 -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1])' \
    "$FORK_OUT/bin/hexciri-agent-usage-agy" || die "python syntax check failed on patched hexciri-agent-usage-agy"
fi
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/agents/Agent.qml" || warn "qmllint reported issues on patched Agent.qml (missing Quickshell imports also trip it; see output above)"
  qmllint "$FORK_OUT/shell/plugins/agents/Main.qml" || warn "qmllint reported issues on patched Main.qml (missing Quickshell imports also trip it; see output above)"
  qmllint "$FORK_OUT/shell/plugins/agents/Panel.qml" || warn "qmllint reported issues on patched Panel.qml (missing Quickshell imports also trip it; see output above)"
else
  info_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi

printf 'agents panel stall fix patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 88: agents panel open no longer stalls on usage/network refresh (PR #20401)"
