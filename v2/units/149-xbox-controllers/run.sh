#!/usr/bin/env bash
# Unit 149-xbox-controllers: Xbox controller stack (BLE privacy, wired xpad kept, no input group, steam-devices; upstream #21258, #8489, #12895, #20586). (legacy patch 149).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-149}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Xbox controller stack (unit 149)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# Wave 9 fix (93 precedent in Wave 5): push-files lands files/ payloads
# as 644 in git, so the runner's mirror installs this bin non-executable;
# legacy install_new_file installed it 755. Restore the bit before the
# validation below (deployment chmods bin/* +x anyway; this only matters
# at patch time, and it keeps the placed tree byte-identical to legacy).
chmod +x "$FORK_OUT/bin/hexciri-apply-bluetooth-privacy"
# --- validation ---
for _bin in hexciri-install-gaming-xbox-controllers hexciri-remove-gaming-xbox-controllers hexciri-apply-bluetooth-privacy hexciri-install-gaming-battlenet hexciri-install-gaming-heroic hexciri-install-gaming-lutris hexciri-install-gaming-retroarch; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
if grep -q 'blacklist xpad' "$FORK_OUT/bin/hexciri-install-gaming-xbox-controllers"; then
  die "xbox installer still blacklists xpad, wired controllers stay broken"
fi
if grep -q 'usermod -aG input' "$FORK_OUT/bin/hexciri-install-gaming-xbox-controllers"; then
  die "xbox installer still adds the user to the input group"
fi
grep -q 'hexciri-apply-bluetooth-privacy' "$FORK_OUT/bin/hexciri-install-gaming-xbox-controllers" || die "xbox installer lost the bluetooth-privacy call"
grep -q 'hexciri-apply-bluetooth-privacy --check' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || die "menu lost the bluetooth-privacy --check gate"
for _bin in hexciri-install-gaming-battlenet hexciri-install-gaming-heroic hexciri-install-gaming-lutris hexciri-install-gaming-retroarch; do
  grep -q 'steam-devices' "$FORK_OUT/bin/$_bin" || die "$_bin lost steam-devices"
done
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-apply-bluetooth-privacy"; then
  die "upstream 'omarchy' reference survived in hexciri-apply-bluetooth-privacy"
fi

# No numeric summary: the privacy bin is mirrored from files/ by the
# runner before run.sh, so its "patched: created" line is already in
# the fork log and CHANGED here counts only the anchor edits (Wave 2's
# 120 precedent).
info "  patch 149: Xbox stack (BLE privacy, wired xpad kept, no input group, steam-devices; prebuilt/signed module skipped, Arch kernel)"
