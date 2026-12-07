#!/usr/bin/env bash
# Unit 162-polkit-cancel-pill: Polkit Cancel pill + fingerprint setup reason. (legacy patch 162).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-162}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Polkit Cancel pill + fingerprint setup reason (unit 162)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
grep -q 'cancelRevealed' "$FORK_OUT/shell/plugins/polkit/PolkitAgent.qml" || die "PolkitAgent.qml lost cancelRevealed"
grep -q 'id: cancelPill' "$FORK_OUT/shell/plugins/polkit/PolkitAgent.qml" || die "PolkitAgent.qml lost the cancel pill"
grep -q 'packagedHelper' "$FORK_OUT/shell/plugins/panels/fingerprint/Enrollment.qml" || die "Enrollment.qml lost packagedHelper"
grep -q 'matchesProgram' "$FORK_OUT/shell/plugins/polkit/PolkitModel.js" || die "PolkitModel.js lost matchesProgram"
grep -q 'fingerprint.authorize' "$FORK_OUT/shell/plugins/polkit/PolkitModel.js" || die "PolkitModel.js lost the fingerprint message translation"
node --check "$FORK_OUT/shell/plugins/polkit/PolkitModel.js" || die "PolkitModel.js fails node --check"
printf 'polkit cancel pill patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 162: polkit Cancel pill + fingerprint setup reason (policy file skipped, needs hexciri-sync follow-up)"
