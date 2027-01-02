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
bash -n "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh fails bash -n after unit 201 edits"
[ ! -e "$FORK_OUT/shell/plugins/panels/vm" ] || unit_die "$UNIT_ID" "VM panel survived cleanup"
for _vm_bin in hexciri-vm hexciri-windows-vm hexciri-hw-vm; do
  [ ! -e "$FORK_OUT/bin/$_vm_bin" ] || unit_die "$UNIT_ID" "VM bin survived cleanup: $_vm_bin"
done
unset _vm_bin
if grep -RInE 'panels/vm|hexciri-vm(\b|$)|hexciri-windows-vm|windowsVm|omamox|ownerSetup\.tip\.windows|manual:28-windows-vm\.md' \
  "$FORK_OUT" 2>/dev/null | grep -v '/__pycache__/' | grep -q .; then
  unit_die "$UNIT_ID" "VM panel/bins/i18n/menu references remain"
fi
grep -qF '2027-01-02: remove stale VM panel/CLI leftovers on late machines' "$INSTALLER_DIR/install.sh" \
  || unit_die "$UNIT_ID" "late-machine VM cleanup step missing from install.sh"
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
bash -n "$FORK_OUT/bin/hexciri-repo-pkgs" || unit_die "$UNIT_ID" "bash -n failed on hexciri-repo-pkgs"
chmod +x "$FORK_OUT/bin/hexciri-repo-pkgs"
# The edited wrapper must still parse, in both its homes.
bash -n "$INSTALLER_DIR/hexciri-update-hexciri" || unit_die "$UNIT_ID" "bash -n failed on edited hexciri-update-hexciri"
bash -n "$FORK_OUT/bin/hexciri-update-hexciri" || unit_die "$UNIT_ID" "bash -n failed on fork hexciri-update-hexciri"
node --check "$FORK_OUT/shell/plugins/menu/MenuModel.js" || unit_die "$UNIT_ID" "MenuModel.js fails node --check"
grep -q 'function cardWidth(configured, own)' "$FORK_OUT/shell/plugins/menu/MenuModel.js" || unit_die "$UNIT_ID" "MenuModel.js lost cardWidth"
grep -q 'appearance.workspace-layout.monocle' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost monocle layout row"
grep -q '"trigger.power-profile".*"provider":"power-profiles"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost power profile trigger row"
grep -q '"install.hexciri-pkgs".*"command":"hexciri-repo-pkgs list"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost dynamic install.hexciri-pkgs provider"
grep -q '"install.hexciri-pkgs".*"action":"hexciri-repo-pkgs install"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "menu jsonc lost install.hexciri-pkgs action"
if grep -q '"install\.hyprsm"\|"install\.hyprcalc"\|"install\.hexciri-pkgs\.hyprsm"\|"install\.hexciri-pkgs\.hyprcalc"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc"; then
  unit_die "$UNIT_ID" "hardcoded install.hexciri-pkgs/install hyprsm/hyprcalc rows survived"
fi
python3 - "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" <<'PY' || unit_die "$UNIT_ID" "Hexciri Pkgs is not the first Install submenu or invalid jsonc"
import json, re, sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
install_rows = [l for l in lines if '"install.' in l]
assert install_rows[0].lstrip().startswith('"install.hexciri-pkgs"'), install_rows[0]
raw = "\n".join(l for l in lines if not l.lstrip().startswith("//"))
raw = re.sub(r",(\s*[}\]])", r"\1", raw)
parsed = json.loads(raw)
prov = parsed["install.hexciri-pkgs"]["provider"]
assert prov["command"] == "hexciri-repo-pkgs list", prov
assert prov["action"] == "hexciri-repo-pkgs install", prov
assert prov["volatile"] is True, prov
PY
_pkg_fixture=$(mktemp -d)
trap 'rm -rf "$_pkg_fixture"' EXIT
cat > "$_pkg_fixture/pacman" <<'EOF'
#!/bin/bash
printf '%s\n' \
  'hexciri hyprcalc 0.1.0-2 [installed]' \
  'hexciri hyprshot 1.3.0-1' \
  'hexciri hyprtoolkit 0.9.0-3 [installed: 0.9.0-2]' \
  'hexciri maplemono-nf 8.0-1 [installed]' \
  'hexciri hwe 0.2.21.hwe.1.g92c9d82 [installed]'
EOF
chmod +x "$_pkg_fixture/pacman"
_listed="$(PATH="$_pkg_fixture:$PATH" "$FORK_OUT/bin/hexciri-repo-pkgs" list)"
printf '%s\n' "$_listed" | grep -qx $'hyprcalc\thyprcalc\thyprcalc' || unit_die "$UNIT_ID" "hexciri-repo-pkgs failed [installed] row"
printf '%s\n' "$_listed" | grep -qx $'hyprshot\thyprshot\t' || unit_die "$UNIT_ID" "hexciri-repo-pkgs failed uninstalled row"
printf '%s\n' "$_listed" | grep -qx $'hyprtoolkit\thyprtoolkit\thyprtoolkit' || unit_die "$UNIT_ID" "hexciri-repo-pkgs failed [installed: old] row"
printf '%s\n' "$_listed" | grep -qx $'maplemono-nf\tmaplemono-nf\tmaplemono-nf' || unit_die "$UNIT_ID" "hexciri-repo-pkgs failed maplemono-nf row"
printf '%s\n' "$_listed" | grep -qx $'hwe\thwe\thwe' || unit_die "$UNIT_ID" "hexciri-repo-pkgs failed hwe install row"
info "  repo sync: hexciri repo-sync + dynamic hexciri-repo-pkgs provider installed (sync code only; Hexciri Pkgs lists all [hexciri] packages live)"
