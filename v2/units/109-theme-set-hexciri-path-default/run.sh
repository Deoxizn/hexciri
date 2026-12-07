#!/usr/bin/env bash
# Unit 109-theme-set-hexciri-path-default: Default + export HEXCIRI_PATH in hexciri-theme-set so the install-time theme apply works. (legacy patch 109).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-109}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Default + export HEXCIRI_PATH in hexciri-theme-set so the install-time theme apply works (unit 109)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
bash -n "$FORK_OUT/bin/hexciri-theme-set" || die "bin/hexciri-theme-set fails bash -n after the HEXCIRI_PATH default"
grep -q 'HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the HEXCIRI_PATH default"
grep -q '^export HEXCIRI_PATH$' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the HEXCIRI_PATH export"
[ "$(grep -c 'HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"' "$FORK_OUT/bin/hexciri-theme-set")" = "1" ] || die "theme-set HEXCIRI_PATH default occurs more than once"
[ "$(grep -c '^export HEXCIRI_PATH$' "$FORK_OUT/bin/hexciri-theme-set")" = "1" ] || die "theme-set HEXCIRI_PATH export occurs more than once"
grep -q 'HEXCIRI_THEMES_PATH="$HEXCIRI_PATH/themes"' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the HEXCIRI_THEMES_PATH assignment"
[ -x "$FORK_OUT/bin/hexciri-theme-set" ] || die "bin/hexciri-theme-set is not executable"

printf 'theme-set HEXCIRI_PATH default patch: %d file edits applied\n' "$CHANGED"
info "  patch 109: hexciri-theme-set defaults + exports HEXCIRI_PATH (install-time theme apply no longer fails)"
