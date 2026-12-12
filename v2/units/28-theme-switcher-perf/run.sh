#!/usr/bin/env bash
# Unit 28-theme-switcher-perf: Theme switcher / icon-scan perf (upstream #20129). (legacy patch 28).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-28}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Theme switcher / icon-scan perf (unit 28)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
for _f in bin/hexciri-theme-set-icons bin/hexciri-theme-switcher shell/services/desktop-entries.sh; do
  if [ -f "$FORK_OUT/$_f" ]; then
    bash -n "$FORK_OUT/$_f" || die "bash -n failed on patched $_f"
  fi
done
unset _f
if command -v qmllint >/dev/null 2>&1; then
  for _f in shell/services/AppLibrary.qml shell/services/BrightnessKeys.qml shell/services/PluginRegistry.qml; do
    if [ -f "$FORK_OUT/$_f" ]; then
      qmllint "$FORK_OUT/$_f" || warn "qmllint reported issues on patched $_f (warning only)"
    fi
  done
  unset _f
else
  info_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  theme-switcher-perf: icon scan dedups in awk, two-field icons.revision, batched theme signature, cached max brightness, queued plugin rescans"
