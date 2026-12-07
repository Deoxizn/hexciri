#!/usr/bin/env bash
# Unit 30-preserve-symlinked-configs: Preserve symlinked user configs in text-size, glass, Sunshine, RetroArch (upstream PR #20002). (legacy patch 30).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-30}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Preserve symlinked user configs in text-size, glass, Sunshine, RetroArch (unit 30)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Every edited file must still parse. Missing files were warned and
# skipped above, so only check the ones that exist.
for _f in hexciri-display-text-size hexciri-theme-set-glass hexciri-install-gaming-retroarch hexciri-remove-service-sunshine; do
  if [ -f "$FORK_OUT/bin/$_f" ]; then
    bash -n "$FORK_OUT/bin/$_f" || die "bash -n failed on patched $_f"
  fi
done
unset _f
info "  preserve-symlinked-configs: text-size, glass, RetroArch and Sunshine now write through symlinked configs (#20002)"
