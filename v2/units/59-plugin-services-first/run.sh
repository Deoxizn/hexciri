#!/usr/bin/env bash
# Unit 59-plugin-services-first: Building plugin services before panels and bar widgets (PR #20396). (legacy patch 59).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-59}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Building plugin services before panels and bar widgets (unit 59)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# qmllint when present, warning only (missing Quickshell imports fail it
# even for valid files).
if command -v qmllint >/dev/null 2>&1; then
  if [ -f "$FORK_OUT/shell/shell.qml" ]; then
    qmllint "$FORK_OUT/shell/shell.qml" 2>&1 | head -5 || warn "qmllint reported on shell.qml"
  fi
else
  info_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
# The system-update widget is one shared service now, not a per-monitor bar
# widget (upstream #23121): drop the old widget and its manifest.
rm -f "$FORK_OUT/shell/plugins/bar/widgets/SystemUpdate.qml" \
  "$FORK_OUT/shell/plugins/bar/widgets/SystemUpdate.manifest.json"

printf 'plugin services first patch: %d file edits applied\n' "$CHANGED"
info "  patch 59: plugin services before panels/widgets (PR #20396)"
