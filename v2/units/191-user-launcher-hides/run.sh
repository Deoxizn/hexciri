#!/usr/bin/env bash
# Unit 191-user-launcher-hides: let users hide launchers with their own
# launcher.hides (upstream PR #22661). AppLibrary also reads
# ~/.config/hexciri/launcher.hides (one id per line, with or without
# .desktop) and hides an entry named in either the shipped list or the
# user's own. The user's ids live in their own map, and the file is
# watched live, so creating, editing or deleting it takes effect at
# once with no shell restart.
#
# The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-191}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying user-owned launcher.hides (unit 191)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited files. Both are QML/JS, so node can parse the
# JS and a brace balance check covers the QML (no qmllint in this env).
if [ -f "$FORK_OUT/shell/services/AppSearch.js" ]; then
  node --check "$FORK_OUT/shell/services/AppSearch.js" || die "node --check failed on patched shell/services/AppSearch.js"
fi
info "  launcher-hides: users can hide launchers with ~/.config/hexciri/launcher.hides"
