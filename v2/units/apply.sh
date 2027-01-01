#!/usr/bin/env bash
# Hexciri units runner (Phase 4): applies v2/units/* in MANIFEST order.
# The legacy patch system is gone (v2/patches-legacy/ deleted, Phase 4);
# every fork edit lives in a unit now. The MANIFEST order is the
# original MANIFEST order with each converted patch replaced in place
# by its unit, so the placed tree is byte-identical to the old
# combined run.
# Design: ~/workspace/hexciri-refactor/design.md §6 (Phase 2) and
# ~/workspace/hexciri-phase4/README.md (Phase 4 teardown).
#
# Called by v2/install.sh's patch phase (the ONLY caller in the
# installer; install.sh passes HEXCIRI_UNITS_TREE=fresh) and runnable
# standalone:
#   bash v2/units/apply.sh [FORK_OUT]
# FORK_OUT may also come from the environment. Env: HEXCIRI_PATH,
# HEXCIRI_REPO_ROOT, INSTALLER_DIR, FORK_LOG, _patch_log, PINNED_SHA.
# A unit failure dies naming the failing entry, so the installer never
# continues onto a half-patched fork.
#
# Env:
#   HEXCIRI_UNITS_TREE=fresh (default) | cached
#     fresh:  FORK_OUT is always a fresh upstream tree
#             (127's patched-fork restore is gone; a patch-cache hit
#             skips the whole phase via SKIP_PATCHES=1), so the unit
#             decide logic would state-skip unchanged units whose
#             work is missing from the fresh tree. Full mode: every
#             unit runs, state is still written after success.
#     cached: the Phase 1 decide logic (state-skip unchanged units).
#             Live: the installer chooses this only when FORK_OUT is
#             the cached PATCHED tree and the state file's cache line
#             matches the saved patch fingerprint (install.sh fork-cache
#             check). A full replay onto the patched tree is unsafe
#             (bare probe: 24 units are not idempotent on replay), so
#             when the decide logic lands on full mode in cached mode
#             this script exits 3 WITHOUT running any unit, and the
#             caller restores the cached upstream tree and re-runs fresh.
#             The harness cached-replay probe also uses this mode.
#   HEXCIRI_PATCH_FP: the current patch fingerprint (install.sh). Written
#             into the state file as the `cache` line, so the state is
#             bound to the exact cached tree it describes. Unset (harness /
#             standalone runs) writes `cache unknown`.
#
# Per unit, in MANIFEST order (Phase 1 decide/run, design §2.7):
#   1. Compute the unit sha (unit-meta.py: every file in the unit dir).
#   2. Cached mode only: if the sha matches unit-state v2, skip it
#      entirely (do not run run.sh at all). Count as state-skipped.
#   3. Else run it: mirror files/ into $FORK_OUT (modes normalized
#      to 755/644 by executability, never copied from the checkout),
#      validate steps/ (steps run in the provision phase, not here),
#      run run.sh if present (fork work). A changed unit with
#      anchor_edit = true forces a full replay, and so does a changed
#      unit whose fork write-set intersects a LATER unit's write-set
#      (unit-meta.py overlaps): the later unit's work would be
#      clobbered by the re-run and never restored, since the later
#      unit is skipped as unchanged (62 vs 146, 63 vs 143).
#   4. After ALL units succeed, write the unit state (it describes
#      the saved tree, never an unsaved one — same rule as patch 127).
#
# State file (design §2.7): ${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/unit-state
#   hexciri-unit-state-v1
#   pin <PINNED_SHA>
#   cache <PATCH_FP>         # the patch fingerprint of the cached patched
#                            # tree this state describes (install.sh passes
#                            # it via HEXCIRI_PATCH_FP; `unknown` when unset).
#                            # Absent in pre-fix state files: the reader
#                            # treats a missing cache line as unknown and
#                            # the installer refuses the incremental path.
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
# Run id for warn_once: the parent (install.sh, or the sim harness) keeps
# the same pid across both replay passes of one install.
export HEXCIRI_RUN_ID="${HEXCIRI_RUN_ID:-$PPID}"
# shellcheck disable=SC1091
. "$UNIT_LIB"

UNITS_TREE="${HEXCIRI_UNITS_TREE:-fresh}"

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

# Units run in MANIFEST order (Phase 4: no legacy tail, no merged
# order). The MANIFEST order is the original MANIFEST order with each
# converted patch replaced in place by its unit. The `after` field in
# unit.toml is now historical metadata only; nothing reads it for
# ordering.
_TOTAL="${#UNIT_IDS[@]}"

# --- decide: full replay vs per-unit skip (design §2.7) ---
# Fresh mode (Phase 2 default): FORK_OUT is a fresh upstream tree,
# so the decide logic would state-skip units whose work is missing.
# Cached mode: the Phase 1 decide logic, unchanged.
declare -A _skip=()
_MODE="full"
# Why full (for the cached-mode exit-3 message below): the default reason
# is an invalid state file; the order check and the decide loop override
# it when they are the reason.
_FULL_REASON="no valid unit state (missing, corrupt, pin mismatch, or fork-out lacks bin/hexciri)"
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
      # The `cache <patch-fingerprint>` binding line (line 3 in post-fix
      # state files) is not a unit line; pre-fix files have no such line.
      case "$_line" in
        'cache '*) continue ;;
      esac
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
          if [ "$_ae" = "true" ]; then _MODE="full"; _FULL_REASON="changed anchor_edit unit $_u"; break; fi
          # Overlap guard (unit-state fix, 2026-12-07): a changed unit
          # whose fork write-set intersects a LATER unit's write-set
          # cannot re-run incrementally. Its re-run would clobber the
          # later unit's work, and the later unit is skipped as
          # unchanged, so the work would never come back: 62 mirrors
          # etc/systemd/system/user@.service.d/20-hexciri-memory.conf
          # and 146 edits that same file, so re-running 62 alone
          # silently drops 146's edit. Force a full replay instead.
          # A failed overlap check fails safe (full replay).
          _later=()
          _past=0
          for _m in "${UNIT_IDS[@]}"; do
            [ "$_past" = "1" ] && _later+=("$_m")
            [ "$_m" = "$_u" ] && _past=1
          done
          if [ "${#_later[@]}" -gt 0 ]; then
            if ! _collide="$(python3 "$UNIT_META" overlaps "$UNITS_DIR/$_u" "$UNITS_DIR" "${_later[@]}" 2>/dev/null)"; then
              _MODE="full"; _FULL_REASON="overlap check failed for changed unit $_u"; break
            fi
            if [ -n "$_collide" ]; then
              _MODE="full"; _FULL_REASON="changed unit $_u shares fork paths with later unit(s): $(printf '%s' "$_collide" | tr '\n' ' ' | sed 's/ *$//')"; break
            fi
          fi
        else
          if [ "$_seen_new" = "1" ]; then _MODE="full"; _FULL_REASON="new unit before unchanged unit $_u"; break; fi
          _skip["$_u"]=1
        fi
      done
    else
      _FULL_REASON="unit order in state differs from MANIFEST"
    fi
  fi
fi
printf 'units: mode %s (units-tree %s, %s unit(s))\n' "$_MODE" "$UNITS_TREE" "${#UNIT_IDS[@]}" >>"$_patch_log"
# Cached mode, full replay needed: refuse. A full replay onto the
# already-patched tree is unsafe (bare probe: 24 units are not
# idempotent on replay), so run nothing and exit 3; the caller restores
# the cached upstream tree and re-runs fresh. Exit 3 is distinct from
# 1 (a unit failed): it means "needs a fresh tree", not "broken".
if [ "$UNITS_TREE" = "cached" ] && [ "$_MODE" = "full" ]; then
  printf 'units: cached decide needs a full replay (%s), refusing to replay onto the patched tree (exit 3: caller restores the upstream tree and re-runs fresh)\n' "$_FULL_REASON" >>"$_patch_log"
  exit 3
fi

# --- rebase decide (incremental, upstream changed; Dec 2026) ---
# When install.sh passes a fork-changed list (HEXCIRI_FORK_CHANGED) and
# the cached patched tree (HEXCIRI_CACHED_FORK_OUT), and a valid unit
# state exists, skip units that did not change and do not touch any
# fork-changed file. Their output is restored from the cached patched
# tree (see _restore_unit below). Only changed units and units touching
# fork-changed files run. This is what makes an update apply only what
# changed even when the upstream fork moved: the fork no longer
# invalidates the whole cache. The state file's pin/cache lines are
# ignored here (the fork moved, so they cannot match); only the
# per-unit hashes are compared, and those are pin-independent.
# Falls back to full replay when the rebase inputs are missing, the
# state is invalid, or the overlap / anchor guard triggers. Cached mode
# is untouched; this only applies to fresh mode.
_REBASE=0
declare -A _rebase_skip=()
if [ "$UNITS_TREE" = "fresh" ] && [ -n "${HEXCIRI_FORK_CHANGED:-}" ] && [ -f "$HEXCIRI_FORK_CHANGED" ] && [ -n "${HEXCIRI_CACHED_FORK_OUT:-}" ] && [ -d "$HEXCIRI_CACHED_FORK_OUT" ] && [ -f "$HEXCIRI_CACHED_FORK_OUT/bin/hexciri" ] && [ -f "$STATE" ]; then
  declare -A _rb_sha=()
  _rb_ok=0
  if [ "$(head -1 "$STATE" 2>/dev/null)" = "hexciri-unit-state-v1" ]; then
    _rb_state_cache="$(sed -n '3p' "$STATE" 2>/dev/null)"
    _rb_tree_fp="$(cat "$(dirname "$HEXCIRI_CACHED_FORK_OUT")/patch-fingerprint" 2>/dev/null || true)"
    if [ -n "$_rb_tree_fp" ] && [ "$_rb_state_cache" = "cache $_rb_tree_fp" ]; then
      _rb_ok=1
      while IFS= read -r _line || [ -n "$_line" ]; do
        case "$_line" in
          'hexciri-unit-state-v1'|'pin '*|'cache '*) continue ;;
        esac
        _sha="${_line%%  *}"; _id="${_line##*  }"
        if [ -z "$_sha" ] || [ -z "$_id" ] || [ "$_sha" = "$_line" ]; then _rb_ok=0; break; fi
        _rb_sha["$_id"]="$_sha"
      done < "$STATE" 2>/dev/null
    else
      printf 'units: rebase not possible (unit-state cache line does not match cached fork-out patch-fingerprint), full replay\n' >>"$_patch_log"
    fi
  fi
  if [ "$_rb_ok" = "1" ]; then
    _REBASE=1
    _rb_full=0
    _rb_seen_new=0
    declare -A _rb_run=()
    # Pass 1: decide run/skip per unit. A unit runs when it is new, when
    # its content changed, or when it touches a fork-changed file. A
    # changed unit that is anchor_edit forces a full replay (same rule
    # as cached mode); a new unit before an unchanged unit does too.
    for _u in "${UNIT_IDS[@]}"; do
      _sha="$(python3 "$UNIT_META" sha "$UNITS_DIR/$_u")"
      if [ -z "${_rb_sha[$_u]:-}" ]; then
        _rb_run["$_u"]=1
        _rb_seen_new=1
      elif [ "${_rb_sha[$_u]}" != "$_sha" ]; then
        _rb_run["$_u"]=1
        _ae="$(python3 "$UNIT_META" get "$UNITS_DIR/$_u" anchor_edit)"
        if [ "$_ae" = "true" ]; then _rb_full=1; _FULL_REASON="changed anchor_edit unit $_u (rebase)"; break; fi
      else
        if python3 "$UNIT_META" touches "$UNITS_DIR/$_u" "$HEXCIRI_FORK_CHANGED" >/dev/null 2>&1; then
          _rb_run["$_u"]=1
        else
          if [ "$_rb_seen_new" = "1" ]; then _rb_full=1; _FULL_REASON="new unit before unchanged unit $_u (rebase)"; break; fi
          _rb_run["$_u"]=0
          _rebase_skip["$_u"]=1
        fi
      fi
    done
    # Pass 2: overlap guard. A running unit whose write-set intersects
    # a LATER unit that is skipped would have its new output overwritten
    # by the skipped unit's cached output, so force a full replay. (A
    # later unit that also runs is fine: it overwrites in MANIFEST
    # order, same as a full replay.) Only running units are checked;
    # skipped units cannot clobber anything.
    if [ "$_rb_full" = "0" ]; then
      for _u in "${UNIT_IDS[@]}"; do
        [ "${_rb_run[$_u]:-0}" = "1" ] || continue
        _later=()
        _past=0
        for _m in "${UNIT_IDS[@]}"; do
          [ "$_past" = "1" ] && _later+=("$_m")
          [ "$_m" = "$_u" ] && _past=1
        done
        [ "${#_later[@]}" -gt 0 ] || continue
        if ! _collide="$(python3 "$UNIT_META" overlaps "$UNITS_DIR/$_u" "$UNITS_DIR" "${_later[@]}" 2>/dev/null)"; then
          _rb_full=1; _FULL_REASON="overlap check failed for unit $_u (rebase)"; break
        fi
        if [ -n "$_collide" ]; then
          while IFS= read -r _cid || [ -n "$_cid" ]; do
            [ -n "$_cid" ] || continue
            if [ "${_rb_run[$_cid]:-0}" = "0" ]; then
              _rb_full=1
              _FULL_REASON="unit $_u shares fork paths with skipped later unit $_cid (rebase)"
              break 2
            fi
          done <<EOF
$_collide
EOF
        fi
      done
    fi
    if [ "$_rb_full" = "1" ]; then
      _REBASE=0
      # Clear the skip set: a full replay runs everything.
      _rebase_skip=()
      printf 'units: rebase not possible (%s), full replay\n' "$_FULL_REASON" >>"$_patch_log"
    else
      _MODE="rebase"
    fi
  fi
fi

# --- compact progress (2026-12-03, from legacy apply.sh) ---
# Dec 9 correction (Devi): the progress shows ONLY units actually being
# applied, with their names. Skipped/unchanged units never reach
# _ap_show, so nothing shows when nothing changed. No total and no
# percent: the runner does not know how many units will apply until it
# decides each one, so there is no sensible denominator. Shape:
#   Units: 3 applied (unit-name)
# Dec 9, second correction (Devi): on a fresh-tree full replay every
# unit applies, so "applied" alone still shows all of them. The
# progress shows ONLY units that are NEW or whose content changed since
# the last successful run (hash differs from the saved unit-state, or
# no recorded hash). Unchanged units still APPLY to the fresh tree,
# they just get no progress line. No state file (first install) means
# everything is new, so everything shows, exactly as before.
# Display-only: the filter never affects what applies, only what shows.
# The summary and count file still count every applied unit.
declare -A _disp_sha=()
_disp_has_state=0
if [ -f "$STATE" ] && [ "$(head -1 "$STATE" 2>/dev/null)" = "hexciri-unit-state-v1" ]; then
  while IFS= read -r _line || [ -n "$_line" ]; do
    case "$_line" in
      'hexciri-unit-state-v1'|'pin '*|'cache '*) continue ;;
    esac
    _sha="${_line%%  *}"; _id="${_line##*  }"
    [ -z "$_sha" ] || [ -z "$_id" ] || [ "$_sha" = "$_line" ] && continue
    _disp_sha["$_id"]="$_sha"
  done < "$STATE" 2>/dev/null
  _disp_has_state=1
fi
_AP_COMPACT="${HEXCIRI_COMPACT:-0}"
_AP_TOTAL="$_TOTAL"
_AP_APPLIED=0
_AP_SHOWN=0
_AP_SKIPPED=0
_U_APPLIED=0
_U_SKIPPED=0
# Seed from install.sh's last step-line length (HEXCIRI_PREV_LEN) so the
# first units line clears the step bar's tail. Without it the step line
# (longer than any units line) leaves its tail visible for the first
# ~17 units lines. Unset in standalone runs: 0, as before.
case "${HEXCIRI_PREV_LEN:-0}" in
  ''|*[!0-9]*) _AP_PREV_LEN=0 ;;
  *) _AP_PREV_LEN="${HEXCIRI_PREV_LEN:-0}" ;;
esac
_AP_TERM_WIDTH="${HEXCIRI_TERM_WIDTH:-80}"
# _ap_show <unit-id>: the one progress line, TTY only, \r in place.
# Called only for units the decide logic runs AND the display filter
# counts as new/changed (see the run loop below), never for
# state-skipped units and never for unchanged units on a fresh-tree
# replay. $1 is the unit being applied; the count is the running
# SHOWN total including this unit (not the applied total).
_ap_show() {
  local _line _max _name="${1:-}"
  [ "$_AP_COMPACT" = "1" ] || return 0
  { true >&3; } 2>/dev/null || return 0
  [ -t 3 ] || return 0
  _line="Units: $((_AP_SHOWN + 1)) applied (${_name})"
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

# --- restore skipped units' output from the cached patched tree ---
# Rebase only. A single tree-diff pass (v2/lib/restore-tree.py) copies
# every file whose content differs between the cached patched tree and
# the fresh tree, except fork-changed files (the fresh base stands) and
# files a running unit will rewrite (it re-applies its edit on the fresh
# base). A tree diff is complete by construction: the per-unit write-set
# is a static scan of literals and misses outputs a unit builds
# dynamically (a generated file such as default/hypr/bindings/hexciri.lua
# or icons/*/*.svg.tpl, an edit applied through a loop or a variable, a
# path under a fork top dir the scan does not know). Anything that differs
# and is neither fork-changed nor about to be rewritten is the output of
# a skipped unit, and the cached copy is exactly what a full replay would
# produce for it. Running units execute after this restore, so any file
# they write is overwritten by their own fresh output anyway. The
# per-unit "restored from cache" lines are still logged in the run loop
# below for the skipped units.
if [ "$_REBASE" = "1" ]; then
  _rb_running_writes="$(mktemp)"
  : > "$_rb_running_writes"
  for _u in "${UNIT_IDS[@]}"; do
    [ -n "${_rebase_skip[$_u]:-}" ] && continue
    python3 "$UNIT_META" writes "$UNITS_DIR/$_u" 2>/dev/null >> "$_rb_running_writes" || true
  done
  _restored="$(python3 "$INSTALLER_DIR/lib/restore-tree.py" "$HEXCIRI_CACHED_FORK_OUT" "$FORK_OUT" "${HEXCIRI_FORK_CHANGED:-}" "$_rb_running_writes" "$_patch_log" 2>/dev/null || echo 0)"
  printf 'units: rebase restored %s file(s) from the cached patched tree\n' "$_restored" >>"$_patch_log"
  rm -f "$_rb_running_writes"
fi

# --- run units in MANIFEST order ---
for _id in "${UNIT_IDS[@]}"; do
  if [ "$_MODE" = "incremental" ] && [ -n "${_skip[$_id]:-}" ]; then
    # Display: unchanged units are not listed. Only units that actually
    # applied get a log line; the counters still feed the summary and
    # the count file.
    _U_SKIPPED=$((_U_SKIPPED + 1))
    _AP_SKIPPED=$((_AP_SKIPPED + 1))
    continue
  fi
  if [ "$_REBASE" = "1" ] && [ -n "${_rebase_skip[$_id]:-}" ]; then
    # Rebase: this unit did not change and touches no fork-changed
    # file, so its cached output is identical to a full replay's.
    # Its output was already restored by the tree-diff pass above;
    # count it as skipped.
    printf 'unit %s: restored from cache\n' "$_id" >>"$_patch_log"
    _U_SKIPPED=$((_U_SKIPPED + 1))
    _AP_SKIPPED=$((_AP_SKIPPED + 1))
    continue
  fi
  # Progress: only units the decide logic runs AND the display filter
  # counts as new/changed are shown, with their name. Skipped units
  # never reach here, and unchanged units on a fresh-tree replay apply
  # silently, so a run where nothing changed shows nothing in the
  # progress at all. The unit still runs either way; this only gates
  # the display. The current hash is computed only when a state file
  # exists; without one, everything is new and everything shows.
  # In rebase mode every unit that reaches here runs (changed or
  # fork-touched), so it shows; skipped units continued above.
  _show=1
  if [ "$_REBASE" != "1" ] && [ "$_disp_has_state" = "1" ]; then
    _cur_sha="$(python3 "$UNIT_META" sha "$UNITS_DIR/$_id" 2>/dev/null || true)"
    if [ -n "$_cur_sha" ] && [ -n "${_disp_sha[$_id]:-}" ] && [ "${_disp_sha[$_id]}" = "$_cur_sha" ]; then
      _show=0
    fi
  fi
  if [ "$_show" = "1" ]; then _ap_show "$_id"; fi
  _run_unit "$_id"
  _U_APPLIED=$((_U_APPLIED + 1))
  _AP_APPLIED=$((_AP_APPLIED + 1))
  if [ "$_show" = "1" ]; then _AP_SHOWN=$((_AP_SHOWN + 1)); fi
done

# --- write unit state (only after success; it describes the saved tree) ---
mkdir -p "$STATE_DIR"
{
  printf 'hexciri-unit-state-v1\n'
  printf 'pin %s\n' "$PINNED_SHA"
  printf 'cache %s\n' "${HEXCIRI_PATCH_FP:-unknown}"
  for _u in "${UNIT_IDS[@]}"; do
    printf '%s  %s\n' "$(python3 "$UNIT_META" sha "$UNITS_DIR/$_u")" "$_u"
  done
} > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
# Display: only applied units are listed (above, one line each). When
# nothing applied the tree is up to date; the skipped count is not shown.
if [ "$_U_APPLIED" -gt 0 ]; then
  printf 'units: mode %s, %s applied (of %s total)\n' "$_MODE" "$_U_APPLIED" "$_AP_TOTAL" >>"$_patch_log"
  printf 'units: %s applied (of %s total)\n' "$_AP_APPLIED" "$_AP_TOTAL" >>"$_patch_log"
else
  printf 'units: mode %s, up to date (%s total)\n' "$_MODE" "$_AP_TOTAL" >>"$_patch_log"
  printf 'units: up to date (%s total)\n' "$_AP_TOTAL" >>"$_patch_log"
fi

# Compact count file for install.sh's summary (total applied skipped).
if [ "$_AP_COMPACT" = "1" ] && [ -n "${HEXCIRI_PATCH_COUNT_FILE:-}" ]; then
  printf '%s %s %s\n' "$_AP_TOTAL" "$_AP_APPLIED" "$_AP_SKIPPED" > "$HEXCIRI_PATCH_COUNT_FILE" 2>/dev/null || true
fi
