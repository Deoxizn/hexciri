#!/usr/bin/env bash
# Hexciri fork patch runner: applies v2/patches/* in MANIFEST order to $FORK_OUT.
# Called by v2/install.sh (thin orchestrator) and runnable standalone:
#   bash v2/patches/apply.sh [FORK_OUT]
# FORK_OUT may also come from the environment. Each patch is a standalone
# script; it gets FORK_OUT as $1 plus HEXCIRI_PATH, HEXCIRI_REPO_ROOT,
# INSTALLER_DIR, FORK_LOG and _patch_log from the environment. A patch
# failure dies here with the patch name and exit code, so the installer
# never continues onto a half-patched fork.
#
# Compact mode (2026-12-03, Devi: one line + progress bar): when
# HEXCIRI_COMPACT=1 (set by install.sh), the terminal shows one updating
# line (bar + percent + patch N/M + name) instead of per-patch output.
# Each patch's output is captured to a temp file, appended to the real
# _patch_log (the fork log) when the patch finishes, and classified as
# applied ("patched:" printed) or already current ("already present,
# skipping" only), so install.sh can report the counts in its summary.
# A patch failure still shows on the terminal (fd 4) with the log path.
# Standalone / verbose runs are unchanged: output streams as before.
set -euo pipefail
PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
MANIFEST="$PATCHES_DIR/MANIFEST"
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "apply.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
[ -d "$FORK_OUT" ] || { printf 'ERROR: %s\n' "apply.sh: FORK_OUT is not a directory: $FORK_OUT" >&2; exit 1; }
[ -f "$MANIFEST" ] || { printf 'ERROR: %s\n' "apply.sh: MANIFEST missing: $MANIFEST" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
export FORK_OUT HEXCIRI_PATH HEXCIRI_REPO_ROOT INSTALLER_DIR FORK_LOG _patch_log
# --- Compact progress (2026-12-03) ---
_AP_COMPACT="${HEXCIRI_COMPACT:-0}"
_AP_TOTAL=0
_AP_N=0
_AP_APPLIED=0
_AP_SKIPPED=0
_AP_PREV_LEN=0
_AP_TERM_WIDTH="${HEXCIRI_TERM_WIDTH:-80}"
_AP_TMP=""
if [ "$_AP_COMPACT" = "1" ]; then
  _AP_TOTAL="$(grep -cve '^[[:space:]]*#' -e '^[[:space:]]*$' "$MANIFEST" 2>/dev/null || true)"
  _AP_TOTAL="${_AP_TOTAL:-0}"
  _AP_TMP="$(mktemp /tmp/hexciri-patch-out.XXXXXX 2>/dev/null || echo "")"
  trap 'rm -f "$_AP_TMP" 2>/dev/null || true' EXIT
fi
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
# _ap_show <patch-name>: the one patch-progress line, TTY only, \r in place.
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
_n=0
while IFS= read -r _patch || [ -n "$_patch" ]; do
  case "$_patch" in ''|'#'*) continue ;; esac
  _n=$((_n + 1))
  if [ ! -f "$PATCHES_DIR/$_patch" ]; then
    printf 'ERROR: [hexciri] fork patch %s is listed in MANIFEST but missing from %s\n' "$_patch" "$PATCHES_DIR" >&2
    if [ "$_AP_COMPACT" = "1" ]; then
      { true >&4; } 2>/dev/null && printf 'ERROR: [hexciri] fork patch %s is listed in MANIFEST but missing from %s\nPatch log: %s\n' "$_patch" "$PATCHES_DIR" "$FORK_LOG" >&4
    fi
    exit 1
  fi
  if [ "$_AP_COMPACT" = "1" ]; then
    _AP_N=$((_AP_N + 1))
    _ap_show "$_patch"
    : > "$_AP_TMP" 2>/dev/null || true
    _patch_log="$_AP_TMP" bash "$PATCHES_DIR/$_patch" "$FORK_OUT" || {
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
    bash "$PATCHES_DIR/$_patch" "$FORK_OUT" || {
      _rc=$?
      printf 'ERROR: [hexciri] fork patch %s failed (exit %s), aborting\n' "$_patch" "$_rc" >&2
      exit 1
    }
  fi
done < "$MANIFEST"
[ "$_n" -gt 0 ] || { printf 'ERROR: %s\n' "apply.sh: MANIFEST lists no patches: $MANIFEST" >&2; exit 1; }

# Compact count file for install.sh's summary (total applied skipped).
if [ "$_AP_COMPACT" = "1" ] && [ -n "${HEXCIRI_PATCH_COUNT_FILE:-}" ]; then
  printf '%s %s %s\n' "$_AP_TOTAL" "$_AP_APPLIED" "$_AP_SKIPPED" > "$HEXCIRI_PATCH_COUNT_FILE" 2>/dev/null || true
fi
