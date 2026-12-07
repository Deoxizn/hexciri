#!/usr/bin/env bash
# Unit 56-udisks2-automounter: UDisks2 automounter replaces udiskie (upstream #20412). (legacy patch 56).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-56}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
# --- 0. Guard: install.sh must allowlist drive-* (patch 52's pattern) ---
# The new automounter only ships as a known bin when is_allowed_bin carries
# it; without the entry a future pin would silently drop the upstream file
# and the patch would be the only thing standing between the fork and a
# missing automounter.
grep -qF 'drive-*' "$HEXCIRI_REPO_ROOT/v2/install.sh" 2>/dev/null || die "v2/install.sh does not list drive-* in the bin allowlist, add it before this patch can apply (upstream bin/omarchy-drive-automount would otherwise never ship)"
if grep -q '^  udiskie$' "$HEXCIRI_REPO_ROOT/v2/install.sh" 2>/dev/null; then
  warn "v2/install.sh still lists udiskie in CORE_PKGS; companion edit swaps it for udisks2 and updates the lines 712-713 comment + line 4725 health check"
fi


CHANGED=0
step "Applying UDisks2 automounter replaces udiskie (unit 56)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# Wave 12 fix (93 precedent in Wave 5): push-files lands files/
# payloads as 644 in git, so the runner's mirror installs these bins
# non-executable; legacy create_file installed them 755. Restore the
# bits before the validation below (deployment chmods bin/* +x anyway;
# this only matters at patch time, and it keeps the placed tree
# byte-identical to legacy).
chmod +x "$FORK_OUT/bin/hexciri-drive-automount"
chmod +x "$FORK_OUT/bin/hexciri-drive-unlock"

# No numeric summary: the two bins are mirrored from files/ by the
# runner before run.sh, so their "patched: created" lines are already
# in the fork log and CHANGED here counts only the anchor edits
# (Wave 2's 120 precedent).
# bash syntax check on both new bins: a bad embed here would break
# automount for every removable drive.
bash -n "$FORK_OUT/bin/hexciri-drive-automount" || die "bash -n failed on bin/hexciri-drive-automount"
bash -n "$FORK_OUT/bin/hexciri-drive-unlock" || die "bash -n failed on bin/hexciri-drive-unlock"

info "  patch 56: udiskie replaced by bash UDisks2 automounter (upstream #20412)"
