#!/usr/bin/env bash
# Unit 40-fingerprint-pam-apply: Fingerprint PAM-apply helper + setup refactor (upstream PR #20337 PAM slice). (legacy patch 40).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py), except where unit.toml records a
# deliberate Wave 3 adaptation; run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-40}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
export PY_COUNT_FILE="$(mktemp)"
CHANGED=0
step "Applying Fingerprint PAM-apply helper + setup refactor (unit 40)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
rm -f "$PY_COUNT_FILE"

# Syntax-check the edited files. Both are bash.
bash -n "$FORK_OUT/bin/hexciri-apply-fingerprint-pam" || die "bash -n failed on patched hexciri-apply-fingerprint-pam"
bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint" || die "bash -n failed on patched hexciri-setup-security-fingerprint"

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  fingerprint-pam-apply: fingerprint PAM config now lives in hexciri-apply-fingerprint-pam (PR #20337 portable slice; panel not built)"
