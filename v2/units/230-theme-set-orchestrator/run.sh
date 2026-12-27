#!/usr/bin/env bash
# Unit 230-theme-set-orchestrator: stage 1 of #8720 orchestrator prep.
# Maps theme-set sections, extracts the Hexciri integrations into
# bin/hexciri-theme-set-functions (sourced by theme-set + 92-splash hook),
# leaves legacy colors.toml apply behavior unchanged, and runs the legacy
# apply test. No upstream #8720 theme-set merge here.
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
step "Mapping theme-set sections + extracting Hexciri integrations (unit 230)"
_PY_OUT="$(mktemp)"
python3 "$UNIT_DIR/edits/block00.py" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/block00.py failed"; }
cat "$_PY_OUT"
case "$(cat "$_PY_OUT")" in
  *patched:*) CHANGED=1 ;;
esac
rm -f "$_PY_OUT"

bash -n "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "bin/hexciri-theme-set fails bash -n after wiring functions"
grep -Fq 'bin/hexciri-theme-set-functions' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set does not source bin/hexciri-theme-set-functions"
grep -Fq 'hexciri_theme_set_hooks_run "$THEME_NAME"' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the hooks integration call"
grep -Fq 'hexciri_theme_set_is_repo_clone "$source"' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the link integration call"
grep -Fq 'hexciri_theme_set_restart_shell' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the shell restart call"
grep -Fq 'hexciri_theme_set_record_applied_state "$THEME_NAME"' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the applied-state call"
grep -Fq 'hexciri_theme_set_icons_sync' "$FORK_OUT/bin/hexciri-theme-set" || unit_die "$UNIT_ID" "theme-set lost the icons-sync call"

if [ "$CHANGED" = "1" ]; then
  info "  theme-set: functions/hooks extraction wired (splash, hooks, link, login, shutdown)"
else
  info "  theme-set: functions/hooks extraction already wired, skipping"
fi

_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-set-legacy-apply-test.sh"
[ -f "$_TEST" ] || unit_die "$UNIT_ID" "legacy apply test missing: $_TEST"
bash "$_TEST" "$FORK_OUT" "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-splash.sh" || unit_die "$UNIT_ID" "legacy apply test failed"
info "  theme-set: legacy apply test passed (colors.toml, hooks, link, splash/login/shutdown)"
unset _TEST
