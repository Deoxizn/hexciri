#!/usr/bin/env bash
# Unit 24-plugin-manifest-hardening: Plugin manifest hardening (upstream #19961, anchor edits). (legacy patch 24).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-24}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Plugin manifest hardening (unit 24)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# qmllint when present, warning only (Quickshell imports are not all
# resolvable here). The legacy lseek-to-EOF hack is dropped: the python
# block writes to run.sh stdout (a temp file the runner appends), not
# to a shared >>$_patch_log fd, so there is nothing to clobber.
if command -v qmllint >/dev/null 2>&1; then
  for _f in shell/services/PluginRegistry.qml shell/shell.qml; do
    if [ -f "$FORK_OUT/$_f" ]; then
      qmllint "$FORK_OUT/$_f" || warn "qmllint reported issues on patched $_f (warning only)"
    fi
  done
  unset _f
else
  warn_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
printf 'plugin-manifest-hardening patch: %d file edits applied\n' "$CHANGED"
info "  plugin-manifest-hardening: manifest scan framed by line count, __proto__ ids rejected, stale async plugin loads dropped"
