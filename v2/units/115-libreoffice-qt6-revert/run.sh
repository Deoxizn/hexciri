#!/usr/bin/env bash
# Unit 115-libreoffice-qt6-revert: Revert the LibreOffice Qt6 VCL backend (upstream PR #21208). (legacy patch 115).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-115}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Revert the LibreOffice Qt6 VCL backend (unit 115)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- Validation: env line and comment gone, anchors intact ---
[ "$(grep -cF 'hl.env("SAL_USE_VCLPLUGIN", "qt6")' "$FORK_OUT/default/hypr/envs.lua" || true)" = "0" ] || die "envs.lua still contains the SAL_USE_VCLPLUGIN line after the patch 115 edit"
[ "$(grep -cF "Use LibreOffice's Qt6 VCL backend" "$FORK_OUT/default/hypr/envs.lua" || true)" = "0" ] || die "envs.lua still contains the LibreOffice Qt6 comment after the patch 115 edit"
[ "$(grep -cF 'hl.env("XDG_SESSION_TYPE", "wayland")' "$FORK_OUT/default/hypr/envs.lua")" = "1" ] || die "envs.lua lost the XDG_SESSION_TYPE anchor"
grep -qF -- "-- Allow better support for screen sharing (Google Meet, Discord, etc)." "$FORK_OUT/default/hypr/envs.lua" || die "envs.lua lost the screen-sharing comment"

printf 'libreoffice qt6 revert patch: %d envs edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 115: LibreOffice Qt6 VCL backend reverted (upstream #21208); headless runs no longer abort"
