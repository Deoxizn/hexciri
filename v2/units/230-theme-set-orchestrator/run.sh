#!/usr/bin/env bash
# Unit 230-theme-set-orchestrator: #8720 orchestrator merge (stage 1 extraction
# + stage 2 upstream theme.toml flow). Sources Hexciri integrations from
# bin/hexciri-theme-set-functions, merges upstream #8720's theme.toml flow
# (unpack/templates/layout/color/mode) into bin/hexciri-theme-set, preserves
# the extracted Hexciri hooks, and runs legacy + theme.toml end-to-end tests.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-230}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod 755 "$FORK_OUT/bin/hexciri-theme-set-functions"
bash -n "$FORK_OUT/bin/hexciri-theme-set-functions" || unit_die "$UNIT_ID" "bin/hexciri-theme-set-functions fails bash -n"

CHANGED=0
step "Mapping theme-set sections + merging #8720 theme.toml orchestrator (unit 230)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  case "$(cat "$_PY_OUT")" in
    *patched:*) CHANGED=1 ;;
  esac
  rm -f "$_PY_OUT"
done
unset _b

bash -n "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "bin/hexciri-theme-set fails bash -n after orchestrator edits"
bash -n "$FORK_OUT/bin/hexciri-theme-unpack" 2>/dev/null || python3 -c "import ast; ast.parse(open('$FORK_OUT/bin/hexciri-theme-unpack').read())" || unit_die "$UNIT_ID" "bin/hexciri-theme-unpack syntax failed"

# Extracted Hexciri hooks must survive the merge.
grep -Fq 'bin/hexciri-theme-set-functions' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set does not source bin/hexciri-theme-set-functions"
grep -Fq 'hexciri_theme_set_hooks_run "$THEME_NAME"' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the hooks integration call"
grep -Fq 'hexciri_theme_set_is_repo_clone "$source"' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the link integration call"
grep -Fq 'hexciri_theme_set_restart_shell' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the shell restart call"
grep -Fq 'hexciri_theme_set_record_applied_state "$THEME_NAME"' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the applied-state call"
grep -Fq 'hexciri_theme_set_icons_sync' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the icons-sync call"
grep -Fq 'hexciri-theme-set-cursors || true' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the headless cursors call"
grep -Fq '  hexciri-theme-set-cursors' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the other-commands cursors call"

# #8720 theme.toml flow must be wired and call the ported bins.
grep -Fq 'hexciri-theme-unpack "${unpack_options[@]}"' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the theme-unpack call"
grep -Fq 'hexciri-theme-set-templates' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the templates call"
grep -Fq 'hexciri-theme-set-layout' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the layout command"
grep -Fq 'HEXCIRI_THEME_KEEP_BACKGROUND' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost KEEP_BACKGROUND mode support"
grep -Fq 'unpack_options=(--untrusted)' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost --untrusted for repo themes"
for _bin in hexciri-theme-unpack hexciri-theme-color hexciri-theme-set-templates hexciri-theme-set-layout hexciri-theme-mode; do
  [ -x "$FORK_OUT/bin/$_bin" ] || unit_die "$UNIT_ID" "missing ported bin: $_bin"
done
unset _bin

if [ "$CHANGED" = "1" ]; then
  info "  theme-set: functions/hooks extraction + #8720 theme.toml flow wired (unpack/templates/layout/color/mode)"
else
  info "  theme-set: orchestrator already wired, skipping"
fi

_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-set-legacy-apply-test.sh"
[ -f "$_TEST" ] || unit_die "$UNIT_ID" "legacy apply test missing: $_TEST"
bash "$_TEST" "$FORK_OUT" "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-splash.sh" || unit_die "$UNIT_ID" "legacy apply test failed"
info "  theme-set: legacy apply test passed (colors.toml theme, hooks, link, splash/login/shutdown)"

_TEST2="$HEXCIRI_REPO_ROOT/v2/tests/theme-set-toml-test.sh"
[ -f "$_TEST2" ] || unit_die "$UNIT_ID" "theme.toml test missing: $_TEST2"
bash "$_TEST2" "$FORK_OUT" || unit_die "$UNIT_ID" "theme.toml end-to-end test failed"
info "  theme-set: theme.toml end-to-end test passed (unpack/templates/layout/color/mode + hooks)"
_TEST3="$HEXCIRI_REPO_ROOT/v2/tests/theme-thpm-hook-test.sh"
[ -f "$_TEST3" ] || unit_die "$UNIT_ID" "THPM hook test missing: $_TEST3"
bash "$_TEST3" "$HEXCIRI_REPO_ROOT" || unit_die "$UNIT_ID" "THPM/Spotify/Steam hook test failed"
info "  theme-set: THPM hook test passed (Spotify backup self-heal + Steam v5 palette)"
unset _TEST _TEST2 _TEST3
