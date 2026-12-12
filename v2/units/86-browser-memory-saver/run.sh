#!/usr/bin/env bash
# Unit 86-browser-memory-saver: Browser Memory Saver policy on <=8 GiB machines (PR #20421). (legacy patch 86).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-86}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Browser Memory Saver policy on <=8 GiB machines (unit 86)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- 4. The edited shell files must still parse ---
bash -n "$FORK_OUT/install/helpers/browser-policy.sh" || die "browser-policy.sh fails bash -n after the low-memory edit"
# The bundled-extension installer is a files/ payload of this unit (the
# browser-extensions port). It is invoked directly by hexciri-default-browser,
# so a syntax error here breaks setting any browser.
bash -n "$FORK_OUT/bin/hexciri-install-browser-extensions" || die "hexciri-install-browser-extensions fails bash -n"

printf 'browser memory saver patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 86: browser Memory Saver policy on <=8 GiB machines (PR #20421)"
