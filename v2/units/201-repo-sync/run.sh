#!/usr/bin/env bash
# Unit 201-repo-sync: separate `hexciri repo-sync` command, decoupled
# from the system update (2026-12-10, Devi: Stellarchi and Noctarchi
# had separate repo sync options so the code could always be up to date
# without having to update the system itself).
#
# The command is a thin wrapper (files/bin/hexciri-repo-sync, mirrored
# by the runner before run.sh) that execs hexciri-update-hexciri
# --sync-only. The block below adds that mode to the wrapper script;
# the git/tarball sync logic lives in exactly one place
# (v2/hexciri-update-hexciri), which `hexciri update` already calls for
# its self-update step, so nothing is duplicated and update behavior
# does not change.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-201}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Adding hexciri repo-sync (unit 201)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# block00.py edits $INSTALLER_DIR/hexciri-update-hexciri (the repo
# wrapper). Unit 08 already copied that file into FORK_OUT/bin/
# earlier in MANIFEST order, so re-copy the edited file or the fork
# would carry the pre---sync-only wrapper. Same cp + chmod as unit 08.
if [ -f "$INSTALLER_DIR/hexciri-update-hexciri" ]; then
  cp -a "$INSTALLER_DIR/hexciri-update-hexciri" "$FORK_OUT/bin/hexciri-update-hexciri"
  chmod +x "$FORK_OUT/bin/hexciri-update-hexciri"
else
  unit_die "$UNIT_ID" "v2/hexciri-update-hexciri not in the installer tree"
fi
# The wrapper ships as files/bin/ (mirrored by the runner before
# run.sh); validate it parses and is executable in the fork. The chmod
# is the 93 precedent: push-files cannot set the exec bit, so a
# 644-mirrored bin would fail the installer's [ -x ] guard.
bash -n "$FORK_OUT/bin/hexciri-repo-sync" || unit_die "$UNIT_ID" "bash -n failed on hexciri-repo-sync"
chmod +x "$FORK_OUT/bin/hexciri-repo-sync"
# The edited wrapper must still parse, in both its homes.
bash -n "$INSTALLER_DIR/hexciri-update-hexciri" || unit_die "$UNIT_ID" "bash -n failed on edited hexciri-update-hexciri"
bash -n "$FORK_OUT/bin/hexciri-update-hexciri" || unit_die "$UNIT_ID" "bash -n failed on fork hexciri-update-hexciri"
node --check "$FORK_OUT/shell/plugins/menu/MenuModel.js" || unit_die "$UNIT_ID" "MenuModel.js fails node --check"
grep -q 'function cardWidth(configured, own)' "$FORK_OUT/shell/plugins/menu/MenuModel.js" || unit_die "$UNIT_ID" "MenuModel.js lost cardWidth"
grep -q 'appearance.workspace-layout.monocle' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost monocle layout row"
grep -q '"trigger.power-profile".*"provider":"power-profiles"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost power profile trigger row"
grep -q '"install.hexciri-pkgs".*"label":"Hexciri Pkgs"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost install.hexciri-pkgs submenu"
grep -q '"install.hexciri-pkgs.hyprsm".*"action":"hexciri-install-and-launch hyprsm hyprsm hyprsm"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost install.hexciri-pkgs.hyprsm row"
grep -q '"install.hexciri-pkgs.hyprcalc".*"action":"hexciri-install-and-launch hyprcalc hyprcalc hyprcalc"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost install.hexciri-pkgs.hyprcalc row"
if grep -q '"install\.hyprsm"\|"install\.hyprcalc"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc"; then
  unit_die "$UNIT_ID" "old top-level install.hyprsm/hyprcalc rows survived"
fi
python3 - "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" <<'PY' || unit_die "$UNIT_ID" "Hexciri Pkgs is not the first Install submenu or wrong child order"
import sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
install_rows = [l for l in lines if '"install.' in l]
assert install_rows[0].lstrip().startswith('"install.hexciri-pkgs"'), install_rows[0]
assert install_rows[1].lstrip().startswith('"install.hexciri-pkgs.hyprsm"'), install_rows[1]
assert install_rows[2].lstrip().startswith('"install.hexciri-pkgs.hyprcalc"'), install_rows[2]
PY
info "  repo sync: hexciri repo-sync installed (sync code only, no system update; run before hexciri update to pull a fix first)"
