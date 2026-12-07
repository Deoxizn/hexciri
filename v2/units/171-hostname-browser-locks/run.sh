#!/usr/bin/env bash
# Unit 171-hostname-browser-locks: Carry browser profile locks over a hostname change (PR #21634). (legacy patch 171).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-171}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Carry browser profile locks over a hostname change (unit 171)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
bash -n "$FORK_OUT/bin/hexciri-setup-hostname" || die "bash -n failed on hexciri-setup-hostname"
grep -q 'old=$(uname -n)' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the old-hostname capture"
grep -q 'new=$(uname -n)' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the new-hostname capture"
grep -q 'SingletonLock' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the SingletonLock loop"
grep -q 'BASH_REMATCH' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the pid carry-over"
grep -q 'sudo hostnamectl set-hostname "$name"' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the set-hostname call"
printf 'hostname browser locks patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 171: carry browser profile locks over a hostname change (upstream #21634; SingletonLock re-point)"
