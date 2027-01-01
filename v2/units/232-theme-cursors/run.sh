#!/usr/bin/env bash
# Unit 232-theme-cursors: port upstream #8720 cursor theming (renderer, stock
# sets, hexciri-cursors CLI, hexciri-theme-set-cursors, i18n/dispatcher wiring,
# installer package + new-account seed) and validate it in isolation.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-232}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

CHANGED=0
step "Porting #8720 theme cursors (unit 232)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  case "$(cat "$_PY_OUT")" in
    *patched:*) CHANGED=1 ;;
  esac
  rm -f "$_PY_OUT"
done
unset _b

chmod 755 "$FORK_OUT/bin/hexciri-cursors" "$FORK_OUT/bin/hexciri-theme-set-cursors"
[ -f "$FORK_OUT/default/cursors/render.py" ] || unit_die "$UNIT_ID" "default/cursors/render.py missing"
for _set in arcade kite monolith; do
  [ -f "$FORK_OUT/default/cursors/sets/$_set/cursors.toml" ] || unit_die "$UNIT_ID" "cursor set missing: $_set"
done
for _set in tint tint-arc tint-tail; do
  [ -f "$FORK_OUT/default/cursors/sets/$_set/tint.toml" ] || unit_die "$UNIT_ID" "Tint cursor set missing: $_set"
done
unset _set
for _py in tint.py tint_shapes.py tint_snap.py; do
  [ -f "$FORK_OUT/default/cursors/$_py" ] || unit_die "$UNIT_ID" "Tint cursor renderer missing: $_py"
  python3 -c "import ast; ast.parse(open('$FORK_OUT/default/cursors/$_py').read())" || unit_die "$UNIT_ID" "Tint cursor $_py syntax failed"
done
[ -f "$FORK_OUT/default/cursors/TINT-LICENSE" ] || unit_die "$UNIT_ID" "Tint license missing"
unset _py
bash -n "$FORK_OUT/bin/hexciri-theme-set-cursors" || unit_die "$UNIT_ID" "hexciri-theme-set-cursors fails bash -n"
python3 -c "import ast; ast.parse(open('$FORK_OUT/bin/hexciri-cursors').read())" || unit_die "$UNIT_ID" "hexciri-cursors syntax failed"
python3 -c "import ast; ast.parse(open('$FORK_OUT/default/cursors/render.py').read())" || unit_die "$UNIT_ID" "render.py syntax failed"
bash -n "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh fails bash -n after cursor edits"
python3 -c "import json; json.load(open('$FORK_OUT/default/i18n/en/cli.json'))" || unit_die "$UNIT_ID" "cli.json invalid after cursor keys"
grep -Fq 'GROUP_DESCRIPTIONS[cursors]=' "$FORK_OUT/bin/hexciri" || unit_die "$UNIT_ID" "dispatcher cursors group missing"

# No stale Omarchy command/path/name leaked into the new files (metadata
# comment tags stay by convention).
if grep -RInE 'omarchy-(cursor|theme-|notification|menu|git-url|i18n)|Omarchy-[0-9a-f]|\.omarchy-cursor|state/omarchy|config/omarchy' \
  "$FORK_OUT/bin/hexciri-cursors" "$FORK_OUT/bin/hexciri-theme-set-cursors" "$FORK_OUT/default/cursors" 2>/dev/null | grep -v '^.*:# omarchy:' | grep -q .; then
  unit_die "$UNIT_ID" "omarchy reference leaked into cursor feature files"
fi

grep -Fq '"appearance.cursor"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "Appearance > Cursor menu entry missing"
grep -Fq '"command":"hexciri-cursors menu"' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || unit_die "$UNIT_ID" "Cursor menu provider missing"

_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-cursor-test.sh"
[ -f "$_TEST" ] || unit_die "$UNIT_ID" "cursor test missing: $_TEST"
bash "$_TEST" "$FORK_OUT" || unit_die "$UNIT_ID" "cursor test failed"
unset _TEST

_MENU_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-cursor-menu-test.sh"
[ -f "$_MENU_TEST" ] || unit_die "$UNIT_ID" "cursor menu test missing: $_MENU_TEST"
bash "$_MENU_TEST" "$FORK_OUT" || unit_die "$UNIT_ID" "cursor menu test failed"
unset _MENU_TEST

if [ "$CHANGED" = "1" ]; then
  info "  theme-cursors: renderer/sets/CLI staged, install.sh deps+seed wired, dispatcher/i18n updated"
else
  info "  theme-cursors: already present, skipping"
fi
