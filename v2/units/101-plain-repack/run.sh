#!/usr/bin/env bash
# Unit 101-plain-repack: plain via the vendored repack (legacy patch 101).
#
# Phase 4 shape: the extracted python block below is verbatim from
# the legacy patch (edits/block00.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-101}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying plain via the vendored repack (unit 101)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
_REPACK_DST="$FORK_OUT/install/repacks/plain"

# --- 5. Everything edited must still parse; the vendored PKGBUILD too ---
bash -n "$FORK_OUT/bin/hexciri-default-editor" || die "bash -n failed on patched hexciri-default-editor"
bash -n "$FORK_OUT/bin/hexciri-pkg-repack-add" || die "bash -n failed on new hexciri-pkg-repack-add"
bash -n "$_REPACK_DST/PKGBUILD" || die "bash -n failed on vendored plain PKGBUILD"
( cd "$_REPACK_DST" && bash -c 'source ./PKGBUILD; [ "$pkgname" = "plain" ] && [ -n "$pkgver" ]' ) || die "vendored plain PKGBUILD does not source as plain with a version"

info "  patch 101: plain installs from the vendored repack now (first repack: v2/repacks/plain/, built by hexciri-pkg-repack-add)"
