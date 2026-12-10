#!/usr/bin/env bash
# Unit 190-plugin-add-placement: hexciri plugin add takes a placement
# (upstream PR #21783). `hexciri plugin add` now accepts `hexciri plugin
# enable`'s placement flags (--section, --index, --before, --after); one
# implies --enable and is validated before anything is cloned, so a typo
# refuses cleanly instead of leaving a disabled plugin behind. A
# placement also skips the interactive placement prompt.
#
# The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-190}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying hexciri plugin add takes a placement (unit 190)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited file. It is bash, so bash -n applies here.
if [ -f "$FORK_OUT/bin/hexciri-plugin-add" ]; then
  bash -n "$FORK_OUT/bin/hexciri-plugin-add" || die "bash -n failed on patched bin/hexciri-plugin-add"
fi
info "  plugin-add-placement: hexciri plugin add takes --section/--index/--before/--after"
