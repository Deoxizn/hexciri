#!/usr/bin/env bash
# Unit 133-theme-install-strip-prefixes: theme install strips omarchy- and hexciri- prefixes (aqua-daydream fix). (legacy patch 133).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-133}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Stripping omarchy- and hexciri- prefixes in theme-install (patch 133)"
CHANGED=0
_TI="$FORK_OUT/bin/hexciri-theme-install"
if [ ! -f "$_TI" ]; then
  warn "  $_TI not in fork output, skipping (partial sim tree)"
else
  _PY_OUT="$(mktemp)"
  python3 "$UNIT_DIR/edits/block00.py" "$_TI" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/block00.py failed"; }
  cat "$_PY_OUT"
  if grep -q "^patched:" "$_PY_OUT"; then
    CHANGED=1
  fi
  rm -f "$_PY_OUT"
fi
unset _TI _PY_OUT

if [ "$CHANGED" = "1" ]; then
  info "theme-install prefix strip patch: 1 file edit applied"
else
  info "theme-install prefix strip patch: 0 file edits applied"
fi
