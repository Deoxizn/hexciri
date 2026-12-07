#!/usr/bin/env bash
# Unit 164-titlebar-logos: Titlebar logos (21 agent -logo pairs + terminal-logo pair, foot.desktop line; upstream #20764, #21079). (legacy patch 164).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-164}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Titlebar logos (unit 164)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# --- validation ---
_logo_arcade=$(ls "$FORK_OUT/icons/arcade/"*-logo.svg.tpl 2>/dev/null | wc -l)
_logo_paper=$(ls "$FORK_OUT/icons/papercraft/"*-logo.svg.tpl 2>/dev/null | wc -l)
[ "$_logo_arcade" = "22" ] || die "expected 22 arcade -logo templates, found $_logo_arcade"
[ "$_logo_paper" = "22" ] || die "expected 22 papercraft -logo templates, found $_logo_paper"
grep -q 'X-Hexciri-Titlebar-Icon=hexciri-terminal-logo' "$FORK_OUT/applications/foot.desktop" || die "foot.desktop lost the titlebar-logo line"
if grep -rq 'omarchy' "$FORK_OUT/icons/arcade/"*-logo.svg.tpl "$FORK_OUT/icons/papercraft/"*-logo.svg.tpl; then
  die "upstream 'omarchy' reference survived in a -logo template"
fi

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  patch 164: titlebar logos (21 agent -logo pairs + terminal-logo pair, foot.desktop line; agent .desktop hunks skipped, no fork target)"
