#!/usr/bin/env bash
# Unit 173-aur-failure-finish: Finish the update when an AUR package fails (upstream #18279). (legacy patch 173).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-173}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Finish the update when an AUR package fails (unit 173)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
bash -n "$FORK_OUT/bin/hexciri-update" || die "bash -n failed on hexciri-update"
grep -q 'aur_updated=1' "$FORK_OUT/bin/hexciri-update" || die "update lost the aur_updated flag"
grep -q 'hexciri-update-aur-pkgs || aur_updated=0' "$FORK_OUT/bin/hexciri-update" || die "update lost the AUR failure tolerance"
grep -q 'update.aurFailed' "$FORK_OUT/bin/hexciri-update" || die "update lost the AUR failure warning"
grep -q "'hexciri update aur pkgs'" "$FORK_OUT/bin/hexciri-update" || die "update lost the AUR retry command"
grep -q 'update.aurFailed' "$FORK_OUT/default/i18n/en/cli.json" || die "cli.json lost update.aurFailed"
grep -q 'hexciri-restart-browser --quiet || true' "$FORK_OUT/bin/hexciri-update" || die "update lost the patch 168 restart-browser call"
printf 'AUR failure finish patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 173: finish the update when an AUR package fails to update (upstream #18279; aur_updated flag, retry warning)"
