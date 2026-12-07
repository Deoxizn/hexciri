#!/usr/bin/env bash
# Unit 174-retroarch-theme: RetroArch Sunset Grid menu that follows the theme (upstream #21620). (legacy patch 174).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-174}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying RetroArch Sunset Grid menu that follows the theme (unit 174)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
for _bin in hexciri-theme-set hexciri-install-gaming-retroarch; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
python3 -m py_compile "$FORK_OUT/bin/hexciri-theme-set-retroarch" || die "hexciri-theme-set-retroarch fails py_compile"
grep -q 'hexciri-theme-set-retroarch' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the retroarch command"
grep -q 'set_cfg menu_driver "rgui"' "$FORK_OUT/bin/hexciri-install-gaming-retroarch" || die "retroarch installer lost the RGUI driver"
grep -q 'rgui_menu_theme_preset "$HOME/.config/retroarch/hexciri/rgui-theme.cfg"' "$FORK_OUT/bin/hexciri-install-gaming-retroarch" || die "retroarch installer lost the preset path"
grep -q 'hexciri-theme-set-retroarch' "$FORK_OUT/bin/hexciri-install-gaming-retroarch" || die "retroarch installer lost the theme-set call"
grep -q 'hexciri-theme-color' "$FORK_OUT/bin/hexciri-theme-set-retroarch" || die "theme-set-retroarch lost the hexciri-theme-color call"
grep -q 'retroarch/hexciri' "$FORK_OUT/bin/hexciri-theme-set-retroarch" || die "theme-set-retroarch lost the hexciri preset dir"
if grep -q 'set_cfg menu_driver "xmb"' "$FORK_OUT/bin/hexciri-install-gaming-retroarch"; then
  die "retroarch installer still sets the XMB driver"
fi
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-theme-set-retroarch"; then
  die "upstream 'omarchy' reference survived in hexciri-theme-set-retroarch"
fi

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  patch 174: give RetroArch a Sunset Grid menu that follows the theme (upstream #21620; RGUI + preset + wallpapers)"
