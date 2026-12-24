#!/usr/bin/env bash
# Unit 50-imv-mpv-calc-float: imv/mpv video defaults + calculator floats (Devi). (legacy patch 50).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-50}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
bash -n "$FORK_OUT/bin/hexciri-mime-defaults" || unit_die "$UNIT_ID" "bash -n failed on mirrored hexciri-mime-defaults"

CHANGED=0
step "Applying imv/mpv video defaults + calculator floats (unit 50)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
grep -q 'o.window({ class = "^(hyprcalc)$" }, { float = true, center = true })' "$FORK_OUT/default/hypr/apps/hexciri.lua" || die "apps/hexciri.lua lost the hyprcalc windowed rule"
# Syntax-check the edited Lua when luac is present (patch 08's conditional
# pattern); no luac on a box just warns, the install-time check covers it.
LUA_FILE="$FORK_OUT/default/hypr/apps/hexciri.lua"
if command -v luac5.1 >/dev/null 2>&1; then luac5.1 -p "$LUA_FILE" || die "Lua syntax check failed on default/hypr/apps/hexciri.lua";
elif command -v luac >/dev/null 2>&1; then luac -p "$LUA_FILE" || die "Lua syntax check failed on default/hypr/apps/hexciri.lua";
else warn "luac not found, skipping Lua syntax check on default/hypr/apps/hexciri.lua"; fi

info "  patch 50: video defaults in the mime table (installed into the fork so the update heal runs), calculator floats"
