#!/usr/bin/env bash
# Unit 168-1password-browser-restart: Restart the browser after installing 1Password. (legacy patch 168).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-168}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Restart the browser after installing 1Password (unit 168)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
for _bin in hexciri-running-browser hexciri-restart-browser hexciri-install-service-1password hexciri-update; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
grep -q 'hexciri-running-browser' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser v2 lost the running-browser check"
grep -q "browsers='chrome|chromium|brave|msedge|firefox'" "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser v2 lost the browser process list"
grep -q -- '--force) reopen=1' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser v2 lost the --force flag"
grep -q 'hexciri-restart-browser --quiet || true' "$FORK_OUT/bin/hexciri-update" || die "update lost the || true on the restart call"
grep -q 'hexciri-restart-browser --force' "$FORK_OUT/bin/hexciri-install-service-1password" || die "1password lost the --force restart"
grep -q 'hexciri-running-browser' "$FORK_OUT/bin/hexciri-install-service-1password" || die "1password lost the running-browser check"
if grep -q 'unit=hexciri-browser-prewarm.service' "$FORK_OUT/bin/hexciri-restart-browser"; then
  die "restart-browser still has the v1 unit line, v2 rewrite did not land"
fi
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-running-browser" "$FORK_OUT/bin/hexciri-restart-browser"; then
  die "upstream 'omarchy' reference survived in a 1password-restart file"
fi
info "  patch 168: restart the browser after installing 1Password (upstream #20979; running-browser check, restart-browser v2)"
