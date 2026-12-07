#!/usr/bin/env bash
# Hexciri unit runner (Phase 1): applies v2/units/* in MANIFEST order.
# Design: ~/workspace/hexciri-refactor/design.md §2.6/§2.7.
#
# Called by v2/install.sh's patch phase (the run_units hook, gated by
# HEXCIRI_UNITS=1) BEFORE v2/patches/apply.sh, and runnable standalone:
#   bash v2/units/apply.sh [FORK_OUT]
# FORK_OUT may also come from the environment. Same env as the legacy
# patch runner: HEXCIRI_PATH, HEXCIRI_REPO_ROOT, INSTALLER_DIR,
# FORK_LOG, _patch_log, PINNED_SHA. A unit failure dies naming the unit
# id, so the installer never continues onto a half-patched fork (same
# guarantee as the patch runner).
#
# Per unit, in MANIFEST order:
#   1. Compute the unit sha (unit-meta.py: every file in the unit dir).
#   2. If the sha matches unit-state v2, skip it entirely (do not run
#      run.sh at all). Count as state-skipped.
#   3. Else run it: mirror files/ into $FORK_OUT (modes normalized
#      to 755/644 by executability, never copied from the checkout —
#      git tracks only the exec bit, so source bits are umask noise),
#      validate steps/ (steps run in the provision phase, not here),
#      run run.sh if present (fork work). A changed unit with anchor_edit = true
#      forces a full replay (design §2.7 residual exception: an anchor
#      edit cannot safely re-run onto a tree holding the old version).
#   4. After all units succeed, write the unit state (it describes the
#      saved tree, never an unsaved one — same rule as patch 127).
#
# Phase 1 scope: the 3 pilot units (134, 170, 145) only. The legacy
# patches for them still run afterwards and skip via their
# already-present guards, so the placed trees are identical whether
# the units or the patches did the work. When HEXCIRI_UNITS=0
# (default) this runner is never invoked and the legacy system runs
# exactly as before.
#
# State file (design §2.7): ${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/unit-state
#   hexciri-unit-state-v1
#   pin <PINNED_SHA>
#   <sha256>  <unit-id>        # one line per unit, in MANIFEST order
set -euo pipefail
UNITS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
MANIFEST="$UNITS_DIR/MANIFEST"
UNIT_LIB="$UNITS_DIR/../lib/unit-lib.sh"
UNIT_META="$UNITS_DIR/../lib/unit-meta.py"
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "units/apply.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
[ -d "$FORK_OUT" ] || { printf 'ERROR: %s\n' "units/apply.sh: FORK_OUT is not a directory: $FORK_OUT" >&2; exit 1; }
[ -f "$MANIFEST" ] || { printf 'ERROR: %s\n' "units/apply.sh: MANIFEST missing: $MANIFEST" >&2; exit 1; }
[ -f "$UNIT_LIB" ] || { printf 'ERROR: %s\n' "units/apply.sh: unit-lib.sh missing: $UNIT_LIB" >&2; exit 1; }
[ -f "$UNIT_META" ] || { printf 'ERROR: %s\n' "units/apply.sh: unit-meta.py missing: $UNIT_META" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNITS_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNITS_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
PINNED_SHA="${PINNED_SHA:-unknown}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/hexciri"
STATE="$STATE_DIR/unit-state"
export FORK_OUT HEXCIRI_PATH HEXCIRI_REPO_ROOT INSTALLER_DIR FORK_LOG _patch_log PINNED_SHA
export UNIT_LIB UNITS_DIR
# shellcheck disable=SC1091
. "$UNIT_LIB"

# --- lint every unit up front (fail fast on schema errors) ---
UNIT_IDS=()
while IFS= read -r _u || [ -n "$_u" ]; do
  case "$_u" in ''|'#'*) continue ;; esac
  UNIT_IDS+=("$_u")
  [ -d "$UNITS_DIR/$_u" ] || die "units/apply.sh: MANIFEST lists $_u but the directory is missing"
  python3 "$UNIT_META" lint "$UNITS_DIR/$_u" >/dev/null || die "units/apply.sh: unit $_u failed lint"
done < "$MANIFEST"
[ "${#UNIT_IDS[@]}" -gt 0 ] || die "units/apply.sh: MANIFEST lists no units: $MANIFEST"
[ "$(printf '%s\n' "${UNIT_IDS[@]}" | sort | uniq -d | wc -l | tr -d ' ')" = "0" ] || die "units/apply.sh: duplicate unit id in MANIFEST"

# --- decide: full replay vs per-unit skip (design §2.7) ---
declare -A _st_sha=()
_st_ids=()
_st_ok=0
if [ -f "$STATE" ] \
  && [ "$(head -1 "$STATE" 2>/dev/null)" = "hexciri-unit-state-v1" ] \
  && [ "$(sed -n '2p' "$STATE" 2>/dev/null)" = "pin $PINNED_SHA" ] \
  && [ -f "$FORK_OUT/bin/hexciri" ]; then
  _st_ok=1
  while IFS= read -r _line || [ -n "$_line" ]; do
    _sha="${_line%%  *}"; _id="${_line##*  }"
    if [ -z "$_sha" ] || [ -z "$_id" ] || [ "$_sha" = "$_line" ]; then _st_ok=0; break; fi
    _st_sha["$_id"]="$_sha"
    _st_ids+=("$_id")
  done < <(tail -n +3 "$STATE" 2>/dev/null)
fi
_MODE="full"
declare -A _skip=()
if [ "$_st_ok" = "1" ]; then
  # Order check: state ids that are also in MANIFEST must appear in the
  # same relative order in both; a reorder forces a full replay.
  _order_ok=1
  _prev=-1
  for _sid in "${_st_ids[@]}"; do
    _mi=-1
    for _i in "${!UNIT_IDS[@]}"; do
      [ "${UNIT_IDS[$_i]}" = "$_sid" ] && { _mi="$_i"; break; }
    done
    [ "$_mi" = "-1" ] && continue
    [ "$_mi" -gt "$_prev" ] || { _order_ok=0; break; }
    _prev="$_mi"
  done
  if [ "$_order_ok" = "1" ]; then
    _MODE="incremental"
    _seen_new=0
    for _u in "${UNIT_IDS[@]}"; do
      _sha="$(python3 "$UNIT_META" sha "$UNITS_DIR/$_u")"
      if [ -z "${_st_sha[$_u]:-}" ]; then
        _seen_new=1
      elif [ "${_st_sha[$_u]}" != "$_sha" ]; then
        _ae="$(python3 "$UNIT_META" get "$UNITS_DIR/$_u" anchor_edit)"
        if [ "$_ae" = "true" ]; then _MODE="full"; break; fi
      else
        if [ "$_seen_new" = "1" ]; then _MODE="full"; break; fi
        _skip["$_u"]=1
      fi
    done
  fi
fi
printf 'units: mode %s (%s unit(s) in MANIFEST)\n' "$_MODE" "${#UNIT_IDS[@]}" >>"$_patch_log"

# --- run one unit: mirror files/, validate steps/, run run.sh ---
_run_unit() {
  local _id="$1" _tmp _rc
  local _dir="$UNITS_DIR/$_id"
  if [ -d "$_dir/files" ]; then
    ( cd "$_dir/files" && find . -type f -print0 | sort -z | while IFS= read -r -d '' _f; do
        _rel="${_f#./}"
        # Mode is derived from executability only (755 / 644), never
        # copied from the source file: git tracks just the exec bit, so
        # the source's exact bits are checkout-umask noise (a clone at
        # umask 0007 yields 660), and the placed mode must be
        # deterministic. Legacy patches pin the same 644/755, so this
        # matches legacy exactly.
        if [ -x "$_dir/files/$_rel" ]; then _mode=755; else _mode=644; fi
        install_file "$_dir/files/$_rel" "$FORK_OUT/$_rel" "$_mode" >>"$_patch_log" 2>&1 || exit 1
      done ) || die "unit $_id: files/ mirror failed"
  fi
  if [ -d "$_dir/steps" ]; then
    for _s in "$_dir"/steps/*.sh; do
      [ -e "$_s" ] || continue
      bash -n "$_s" || die "unit $_id: steps/$(basename "$_s") fails bash -n"
    done
    printf 'unit %s: %s step(s) recorded for the provision phase (not run by apply.sh)\n' "$_id" "$(find "$_dir/steps" -name '*.sh' | wc -l | tr -d ' ')" >>"$_patch_log"
  fi
  if [ -f "$_dir/run.sh" ]; then
    bash -n "$_dir/run.sh" || die "unit $_id: run.sh fails bash -n"
    _tmp="$(mktemp)"
    UNIT_DIR="$_dir" UNIT_ID="$_id" bash "$_dir/run.sh" >"$_tmp" 2>&1 || {
      _rc=$?
      cat "$_tmp" >>"$_patch_log" 2>/dev/null || true
      rm -f "$_tmp"
      printf 'ERROR: [hexciri] unit %s failed (exit %s), aborting\n' "$_id" "$_rc" >&2
      exit 1
    }
    cat "$_tmp" >>"$_patch_log" 2>/dev/null || true
    rm -f "$_tmp"
  fi
  printf 'unit %s: applied\n' "$_id" >>"$_patch_log"
}

_applied=0
_skipped=0
for _u in "${UNIT_IDS[@]}"; do
  if [ "$_MODE" = "incremental" ] && [ -n "${_skip[$_u]:-}" ]; then
    printf 'unit %s: state-skipped (unchanged)\n' "$_u" >>"$_patch_log"
    _skipped=$((_skipped + 1))
    continue
  fi
  _run_unit "$_u"
  _applied=$((_applied + 1))
done

# --- write unit state (only after success; it describes the saved tree) ---
mkdir -p "$STATE_DIR"
{
  printf 'hexciri-unit-state-v1\n'
  printf 'pin %s\n' "$PINNED_SHA"
  for _u in "${UNIT_IDS[@]}"; do
    printf '%s  %s\n' "$(python3 "$UNIT_META" sha "$UNITS_DIR/$_u")" "$_u"
  done
} > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
printf 'units: mode %s, %s applied, %s state-skipped\n' "$_MODE" "$_applied" "$_skipped" >>"$_patch_log"
