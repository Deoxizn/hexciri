#!/usr/bin/env bash
# Hexciri combined runner (Phase 2 cutover): applies v2/units/* and
# v2/patches-legacy/* in ONE merged order that replays the original
# MANIFEST order exactly, so the placed tree is byte-identical to the
# old legacy-only run.
# Design: ~/workspace/hexciri-refactor/design.md §6 (Phase 2).
#
# Called by v2/install.sh's patch phase (the ONLY caller in the
# installer; install.sh passes HEXCIRI_UNITS_TREE=fresh) and runnable
# standalone:
#   bash v2/units/apply.sh [FORK_OUT]
# FORK_OUT may also come from the environment. Same env as the legacy
# patch runner: HEXCIRI_PATH, HEXCIRI_REPO_ROOT, INSTALLER_DIR,
# FORK_LOG, _patch_log, PINNED_SHA. A unit or patch failure dies naming
# the failing entry, so the installer never continues onto a
# half-patched fork (same guarantee as the old patch runner).
#
# Why merged order: several converted units' fork edits anchor on
# files created or modified by earlier legacy patches (94's lpmd.sh
# edit needs patch 90 staging install/hardware/intel/lpmd.sh; 146's
# mem edit needs patch 62's user@.service.d conf; 143's THP edit
# needs patch 63's hexciri-thp.conf; 123's anchors were written
# against the tree after patches 00-122). Units cannot simply run
# first. The merge replays the original MANIFEST order, with each
# converted patch replaced in place by its unit.
#
# Env:
#   HEXCIRI_UNITS_TREE=fresh (default) | cached
#     fresh:  FORK_OUT is always a fresh upstream tree in Phase 2
#             (127's patched-fork restore is gone; a patch-cache hit
#             skips the whole phase via SKIP_PATCHES=1), so the unit
#             decide logic would state-skip unchanged units whose
#             work is missing from the fresh tree. Full mode: every
#             unit runs, state is still written after success.
#     cached: the Phase 1 decide logic (state-skip unchanged units).
#             For Phase 3's incremental restore and the harness
#             cached-replay probe only.
#   HEXCIRI_UNITS_ONLY=1: run units only, skip the legacy tail.
#     For the harness cached/bare probes (a legacy replay onto an
#     already-patched tree dies at patch 08, so the probes must not
#     run it). Not used by the installer.
#   HEXCIRI_LEGACY_DIR / PATCHES_DIR: legacy dir override (sims).
#     Default $INSTALLER_DIR/patches-legacy. If the dir or its
#     MANIFEST is missing, units run alone (Phase 4-ready).
#
# Per unit, in merged order (Phase 1 decide/run, design §2.7):
#   1. Compute the unit sha (unit-meta.py: every file in the unit dir).
#   2. Cached mode only: if the sha matches unit-state v2, skip it
#      entirely (do not run run.sh at all). Count as state-skipped.
#   3. Else run it: mirror files/ into $FORK_OUT (modes normalized
#      to 755/644 by executability, never copied from the checkout),
#      validate steps/ (steps run in the provision phase, not here),
#      run run.sh if present (fork work). A changed unit with
#      anchor_edit = true forces a full replay.
#   4. After ALL entries succeed, write the unit state (it describes
#      the saved tree, never an unsaved one — same rule as patch 127).
#
# Per legacy patch, in merged order (legacy apply.sh, verbatim):
#   compact capture + classification (applied = "patched:" in its
#   output, else already current) + count file. The count file gets
#   the COMBINED totals (units + legacy), so install.sh's summary
#   ("Patches: N total (M applied, K already current)") keeps its
#   meaning. The v1 patch-state file is NOT written or read anywhere
#   in this runner; install.sh deletes it before invoking us.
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

UNITS_TREE="${HEXCIRI_UNITS_TREE:-fresh}"
UNITS_ONLY="${HEXCIRI_UNITS_ONLY:-0}"
LEGACY_DIR="${HEXCIRI_LEGACY_DIR:-${PATCHES_DIR:-$INSTALLER_DIR/patches-legacy}}"
LEGACY_MANIFEST="$LEGACY_DIR/MANIFEST"
LEGACY_OK=0
if [ "$UNITS_ONLY" != "1" ] && [ -d "$LEGACY_DIR" ] && [ -f "$LEGACY_MANIFEST" ]; then
  LEGACY_OK=1
fi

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

# --- legacy MANIFEST (fail fast on a missing entry) ---
LEGACY_IDS=()
if [ "$LEGACY_OK" = "1" ]; then
  while IFS= read -r _p || [ -n "$_p" ]; do
    case "$_p" in ''|'#'*) continue ;; esac
    LEGACY_IDS+=("$_p")
    [ -f "$LEGACY_DIR/$_p" ] || die "units/apply.sh: legacy MANIFEST lists $_p but the file is missing from $LEGACY_DIR"
  done < "$LEGACY_MANIFEST"
  [ "${#LEGACY_IDS[@]}" -gt 0 ] || die "units/apply.sh: legacy MANIFEST lists no patches: $LEGACY_MANIFEST"
fi

# --- merged order: each unit anchored after a legacy entry ---
# The legacy MANIFEST is NOT in numeric order (its one inversion is
# 110-screensaver-prebuilt.sh immediately before 73-screensaver.sh:
# 73's already-current check needs 110's prebuilt ttfx installed
# first), and 94 runs after 110/73 in the original order although
# 94 < 110 numerically. A numeric merge would run 73 before 110 and
# 94 before 110, breaking both. So every Phase 2 unit declares
# `after = [<legacy-entry>]` in unit.toml: the nearest preceding
# LEGACY entry in the original MANIFEST (skipping converted
# predecessors, which no longer exist in the tail). The merge walks
# the legacy MANIFEST in order and emits each unit right after its
# anchor. That replays the original MANIFEST order exactly, with
# each converted patch replaced in place by its unit. An anchor
# that is not in the tail is a hard die (fail fast, never silently
# reorder). With no legacy tail (Phase 4), units run in MANIFEST order.
_merged="$(mktemp /tmp/hexciri-merged-manifest.XXXXXX)"
_merged_sorted="$_merged"
_AP_TMP=""
if [ "${HEXCIRI_COMPACT:-0}" = "1" ]; then
  _AP_TMP="$(mktemp /tmp/hexciri-patch-out.XXXXXX 2>/dev/null || echo "")"
fi
trap 'rm -f "$_merged" "$_AP_TMP" 2>/dev/null || true' EXIT
declare -A _unit_after=()
for _u in "${UNIT_IDS[@]}"; do
  _after="$(python3 "$UNIT_META" get "$UNITS_DIR/$_u" after 2>/dev/null || echo "")"
  _unit_after["$_u"]="$_after"
  if [ "$LEGACY_OK" = "1" ]; then
    [ -n "$_after" ] || die "units/apply.sh: unit $_u has no after anchor (Phase 2 requires one: the nearest preceding legacy entry)"
    _found=0
    for _p in "${LEGACY_IDS[@]}"; do
      [ "$_p" = "$_after" ] && { _found=1; break; }
    done
    [ "$_found" = "1" ] || die "units/apply.sh: unit $_u anchors after $_after, which is not in the legacy MANIFEST"
  fi
done
if [ "$LEGACY_OK" = "1" ]; then
  for _p in "${LEGACY_IDS[@]}"; do
    printf 'legacy\t%s\n' "$_p" >> "$_merged"
    for _u in "${UNIT_IDS[@]}"; do
      if [ "${_unit_after[$_u]}" = "$_p" ]; then
        printf 'unit\t%s\n' "$_u" >> "$_merged"
      fi
    done
  done
else
  for _u in "${UNIT_IDS[@]}"; do
    printf 'unit\t%s\n' "$_u" >> "$_merged"
  done
fi
_TOTAL=$(( ${#UNIT_IDS[@]} + ${#LEGACY_IDS[@]} ))

# --- decide: full replay vs per-unit skip (design §2.7) ---
# Fresh mode (Phase 2 default): FORK_OUT is a fresh upstream tree,
# so the decide logic would state-skip units whose work is missing.
# Cached mode: the Phase 1 decide logic, unchanged.
declare -A _skip=()
_MODE="full"
if [ "$UNITS_TREE" = "cached" ]; then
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
  if [ "$_st_ok" = "1" ]; then
    # Order check: state ids that are also in MANIFEST must appear in
    # the same relative order in both; a reorder forces a full replay.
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
fi
printf 'units: mode %s (units-tree %s, %s unit(s) + %s legacy patch(es))\n' "$_MODE" "$UNITS_TREE" "${#UNIT_IDS[@]}" "${#LEGACY_IDS[@]}" >>"$_patch_log"

# --- compact progress (2026-12-03, from legacy apply.sh) ---
_AP_COMPACT="${HEXCIRI_COMPACT:-0}"
_AP_TOTAL="$_TOTAL"
_AP_N=0
_AP_APPLIED=0
_AP_SKIPPED=0
_U_APPLIED=0
_U_SKIPPED=0
_AP_PREV_LEN=0
_AP_TERM_WIDTH="${HEXCIRI_TERM_WIDTH:-80}"
_ap_bar() {
  local _pct="${1:-0}" _filled _empty _i _bar
  _filled=$((_pct * 20 / 100))
  [ "$_filled" -gt 20 ] && _filled=20
  [ "$_filled" -lt 0 ] && _filled=0
  _empty=$((20 - _filled))
  _bar="["
  _i=0; while [ "$_i" -lt "$_filled" ]; do _bar="$_bar#"; _i=$((_i + 1)); done
  _i=0; while [ "$_i" -lt "$_empty" ]; do _bar="$_bar-"; _i=$((_i + 1)); done
  printf '%s]' "$_bar"
}
# _ap_show <name>: the one progress line, TTY only, \r in place.
_ap_show() {
  local _name="$1" _line _pct _bar _max
  [ "$_AP_COMPACT" = "1" ] || return 0
  { true >&3; } 2>/dev/null || return 0
  [ -t 3 ] || return 0
  _pct=0
  if [ "$_AP_TOTAL" -gt 0 ]; then _pct=$((_AP_N * 100 / _AP_TOTAL)); fi
  _bar="$(_ap_bar "$_pct")"
  _line="$_bar $_pct% Patches: $_AP_N/$_AP_TOTAL ($_name)"
  _max=$((_AP_TERM_WIDTH - 1))
  if [ "${#_line}" -gt "$_max" ]; then _line="${_line:0:$_max}"; fi
  if [ "${#_line}" -lt "$_AP_PREV_LEN" ]; then
    _line="$_line$(printf '%*s' $((_AP_PREV_LEN - ${#_line})) '')"
  fi
  printf '\r%s' "$_line" >&3
  _AP_PREV_LEN="${#_line}"
}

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

# --- run one legacy patch: compact capture + classification ---
_run_legacy() {
  local _patch="$1" _rc
  if [ "$_AP_COMPACT" = "1" ]; then
    : > "$_AP_TMP" 2>/dev/null || true
    _patch_log="$_AP_TMP" bash "$LEGACY_DIR/$_patch" "$FORK_OUT" || {
      _rc=$?
      # The failed patch's captured output goes to the real log first,
      # so the failure is diagnosable, then the error shows on the terminal.
      if [ -n "$_AP_TMP" ] && [ -f "$_AP_TMP" ]; then
        cat "$_AP_TMP" >> "$_patch_log" 2>/dev/null || true
      fi
      printf 'ERROR: [hexciri] fork patch %s failed (exit %s), aborting\n' "$_patch" "$_rc" >&2
      { true >&4; } 2>/dev/null && printf 'ERROR: [hexciri] fork patch %s failed (exit %s), aborting\nPatch log: %s\n' "$_patch" "$_rc" "$FORK_LOG" >&4
      exit 1
    }
    # Patch finished: its output joins the real fork log, then classify.
    if [ -n "$_AP_TMP" ] && [ -f "$_AP_TMP" ]; then
      cat "$_AP_TMP" >> "$_patch_log" 2>/dev/null || true
      if grep -q 'patched:' "$_AP_TMP" 2>/dev/null; then
        _AP_APPLIED=$((_AP_APPLIED + 1))
      else
        _AP_SKIPPED=$((_AP_SKIPPED + 1))
      fi
    fi
  else
    bash "$LEGACY_DIR/$_patch" "$FORK_OUT" || {
      _rc=$?
      printf 'ERROR: [hexciri] fork patch %s failed (exit %s), aborting\n' "$_patch" "$_rc" >&2
      exit 1
    }
    # Non-compact mode has no per-patch classification; count the run
    # as applied so the end-of-run summary stays meaningful.
    _AP_APPLIED=$((_AP_APPLIED + 1))
  fi
}

# --- merged run ---
while IFS="$(printf '\t')" read -r _kind _id || [ -n "$_id" ]; do
  _AP_N=$((_AP_N + 1))
  _ap_show "$_id"
  if [ "$_kind" = "unit" ]; then
    if [ "$_MODE" = "incremental" ] && [ -n "${_skip[$_id]:-}" ]; then
      printf 'unit %s: state-skipped (unchanged)\n' "$_id" >>"$_patch_log"
      _U_SKIPPED=$((_U_SKIPPED + 1))
      _AP_SKIPPED=$((_AP_SKIPPED + 1))
      continue
    fi
    _run_unit "$_id"
    _U_APPLIED=$((_U_APPLIED + 1))
    _AP_APPLIED=$((_AP_APPLIED + 1))
  else
    _run_legacy "$_id"
  fi
done < "$_merged_sorted"

# --- write unit state (only after success; it describes the saved tree) ---
mkdir -p "$STATE_DIR"
{
  printf 'hexciri-unit-state-v1\n'
  printf 'pin %s\n' "$PINNED_SHA"
  for _u in "${UNIT_IDS[@]}"; do
    printf '%s  %s\n' "$(python3 "$UNIT_META" sha "$UNITS_DIR/$_u")" "$_u"
  done
} > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
printf 'units: mode %s, %s applied, %s state-skipped\n' "$_MODE" "$_U_APPLIED" "$_U_SKIPPED" >>"$_patch_log"
printf 'combined: %s total (%s applied, %s skipped)\n' "$_AP_TOTAL" "$_AP_APPLIED" "$_AP_SKIPPED" >>"$_patch_log"

# Compact count file for install.sh's summary (total applied skipped),
# combined units + legacy (legacy apply.sh wrote this before; the
# format is unchanged, only the totals are now combined).
if [ "$_AP_COMPACT" = "1" ] && [ -n "${HEXCIRI_PATCH_COUNT_FILE:-}" ]; then
  printf '%s %s %s\n' "$_AP_TOTAL" "$_AP_APPLIED" "$_AP_SKIPPED" > "$HEXCIRI_PATCH_COUNT_FILE" 2>/dev/null || true
fi
