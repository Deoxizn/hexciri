#!/usr/bin/env bash
# Unit 01-binds: Hexciri binds: Super+Shift+M Spotify, Arch substitutes for Omarchy-only apps. (legacy patch 01).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-01}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Hexciri binds: Super+Shift+M Spotify, Arch substitutes for Omarchy-only apps (unit 01)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
grep -qF 'local activity = o.cmd_present("hyprsm") and "hyprsm" or { tui = "btm" }' "$FORK_OUT/default/hypr/bindings/utilities.lua" || die "utilities.lua lost the direct hyprsm/terminal btm Activity switch"
grep -qF 'o.bind("SUPER + SHIFT + T", "Activity", activity)' "$FORK_OUT/default/hypr/bindings/utilities.lua" || die "utilities.lua lost the Activity bind"
if grep -qF 'tui = o.cmd_present("hyprsm")' "$FORK_OUT/default/hypr/bindings/utilities.lua"; then
  die "utilities.lua still wraps hyprsm in the terminal TUI launcher"
fi
grep -q 'o.cmd_present("hyprcalc")' "$FORK_OUT/default/hypr/bindings/applications.lua" || die "applications.lua lost the hyprcalc/gnome-calculator switch"
if command -v luac >/dev/null 2>&1; then
  luac -p "$FORK_OUT/default/hypr/input.lua" || die "input.lua syntax failed"
fi
grep -q '/etc/xkb/rules/evdev' "$FORK_OUT/default/hypr/input.lua" || die "input.lua lost the /etc/xkb guard for omarchy:shift_caps_compose"
