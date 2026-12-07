#!/usr/bin/env bash
# Unit 66-chromium-vaapi: Hardware video decode/encode flags in Chromium browsers (upstream #20376). (legacy patch 66).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-66}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
FEATURES=(
  AcceleratedVideoDecodeLinuxGL
  AcceleratedVideoDecodeLinuxZeroCopyGL
  AcceleratedVideoEncoder
)


CHANGED=0
step "Applying Hardware video decode/encode flags in Chromium browsers (unit 66)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
_PY_EDITS="$CHANGED"
# --- 2. Live user flags files: the upstream migration, run here ---
# Upstream migrations/1795778751.sh. Same file list, same per-feature
# grep/sed logic, copied verbatim. A missing file is skipped (that browser
# was never installed); a feature already listed is skipped. Runs against
# $HOME, which patch scripts have (patch 49 precedent).
step "Migrating existing browser flags files to hardware video decode/encode"
_LIVE_EDITS=0
for _flags_file in "$HOME"/.config/{chromium,chrome,microsoft-edge-stable,brave,brave-origin}-flags.conf; do
  [[ -f $_flags_file ]] || continue
  for _feature in "${FEATURES[@]}"; do
    _args=$(sed -E 's/(^|[[:space:]])#.*$//' "$_flags_file")
    if grep -Eq -- "(^|[[:space:]])--enable-features=([^[:space:]]*,)?$_feature([,:<[:space:]]|\$)" <<<"$_args"; then
      continue
    fi
    if grep -Eq -- '(^|[[:space:]])--enable-features=' <<<"$_args"; then
      sed -i --follow-symlinks -E \
        -e "s/^(([^#]*[[:space:]])?--enable-features=[^[:space:]#]*)/\1,$_feature/" \
        -e "s/--enable-features=,$_feature/--enable-features=$_feature/" "$_flags_file"
    else
      if [[ -n $(tail -c1 "$_flags_file") ]]; then
        echo >>"$_flags_file"
      fi
      printf '%s\n' "--enable-features=$_feature" >>"$_flags_file"
    fi
    _LIVE_EDITS=$((_LIVE_EDITS + 1))
    printf 'patched: %s gains %s\n' "$_flags_file" "$_feature" >>"$_patch_log"
  done
done
CHANGED=$((CHANGED + _LIVE_EDITS))
if [ "$_LIVE_EDITS" -eq 0 ]; then
  printf 'live flags files: VA-API features already present (or no browser flags files), skipping\n' >>"$_patch_log"
fi

printf 'chromium VA-API patch: %d shipped-flag edits + %d live-file feature adds applied\n' "$_PY_EDITS" "$_LIVE_EDITS" >>"$_patch_log"
info "  patch 66: hardware video decode/encode flags in Chromium browsers"
