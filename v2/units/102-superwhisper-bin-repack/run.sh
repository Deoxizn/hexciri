#!/usr/bin/env bash
# Unit 102-superwhisper-bin-repack: superwhisper-bin via the vendored repack. (legacy patch 102).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-102}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying superwhisper-bin via the vendored repack (unit 102)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
_REPACK_DST="$FORK_OUT/install/repacks/superwhisper-bin"

# --- 4. Everything edited must still parse; the vendored PKGBUILD too ---
bash -n "$FORK_OUT/bin/hexciri-install-dictation-superwhisper" || die "bash -n failed on patched hexciri-install-dictation-superwhisper"
bash -n "$FORK_OUT/bin/hexciri-pkg-repack-add" || die "bash -n failed on hexciri-pkg-repack-add"
bash -n "$_REPACK_DST/PKGBUILD" || die "bash -n failed on vendored superwhisper-bin PKGBUILD"
bash -n "$_REPACK_DST/superwhisper" || die "bash -n failed on vendored superwhisper launcher wrapper"
bash -n "$_REPACK_DST/setup-user" || die "bash -n failed on vendored superwhisper setup-user"
( cd "$_REPACK_DST" && bash -c 'source ./PKGBUILD; [ "$pkgname" = "superwhisper-bin" ] && [ -n "$pkgver" ]' ) || die "vendored superwhisper-bin PKGBUILD does not source as superwhisper-bin with a version"

info "  patch 102: superwhisper-bin installs from the vendored repack now (v2/repacks/superwhisper-bin/, proprietary + MIT, built by hexciri-pkg-repack-add)"
