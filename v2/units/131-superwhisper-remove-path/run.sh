#!/usr/bin/env bash
# Unit 131-superwhisper-remove-path: superwhisper remove unlinks the real panel symlink (vendor omarchy-plugin path). (legacy patch 131).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-131}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying superwhisper remove unlinks the real panel symlink (unit 131)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- Validation: patched remove script must still parse ---
bash -n "$FORK_OUT/bin/hexciri-remove-dictation-superwhisper" || die "bash -n failed on patched hexciri-remove-dictation-superwhisper"
grep -Fq '/opt/superwhisper/assets/omarchy-plugin/superwhisper-panel' "$FORK_OUT/bin/hexciri-remove-dictation-superwhisper" || die "remove script lost the vendor omarchy-plugin unlink target"
grep -Fq '"$config_home/hexciri/plugins/superwhisper-panel"' "$FORK_OUT/bin/hexciri-remove-dictation-superwhisper" || die "remove script lost the renamed hexciri/plugins config path"
[ "$(grep -Fc '/opt/superwhisper/assets/hexciri-plugin/superwhisper-panel' "$FORK_OUT/bin/hexciri-remove-dictation-superwhisper")" = "0" ] || die "remove script still carries the renamed hexciri-plugin unlink target"

printf 'superwhisper-remove-path patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 131: superwhisper remove now unlinks the real panel symlink (vendor omarchy-plugin path)"
