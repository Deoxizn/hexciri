#!/usr/bin/env bash
# Unit 158-passwordless-indicators: Passwordless sudo indicator only while active (PR #20941, partial). (legacy patch 158).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-158}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Passwordless sudo indicator only while active (unit 158)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
grep -q 'revealWhenInactive: false' "$FORK_OUT/shell/plugins/bar/indicators/PasswordlessSudo.qml" || die "PasswordlessSudo lost revealWhenInactive"
if grep -q 'bar.passwordlessSudo"' "$FORK_OUT/default/i18n/en/shell.json"; then
  die "shell.json still has bar.passwordlessSudo"
fi
if grep -q 'inactiveText' "$FORK_OUT/shell/plugins/bar/indicators/PasswordlessSudo.qml"; then
  die "PasswordlessSudo still has inactive text"
fi
printf 'passwordless indicators patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 158: passwordless sudo indicator active-only (login half skipped, no fork target; #20448 skipped)"
