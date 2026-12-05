#!/usr/bin/env bash
# Hexciri fork patch 127: per-patch skip state, stop replaying every
# patch on every update.
#
# The waste (2026-12-04, Devi, dokoz): every `hexciri update` replayed
# ALL 116 patches onto the fork tree, 92 of them doing work, 24 already
# current, even though only one patch was new. The patch fingerprint
# is all-or-nothing: any single patch change invalidates the whole
# cached patched fork, so the installer discards it and replays every
# patch against the pristine upstream tree. That is wasted time and CPU
# on every update for no change.
#
# The fix: a per-patch state file, recorded after every successful
# patch phase, holding the upstream pin plus one (filename, sha256)
# line per patch in MANIFEST order. On the next run, the installer
# compares the current MANIFEST against the recorded state and only
# runs the patches that are new. Unchanged patches are skipped and
# counted separately from "already current". The state file lives
# OUTSIDE the git tree (XDG state dir, ~/.local/state/hexciri/),
# so it never dirties the checkout and never fights git sync.
#
# Safety: a patch only ever runs on a tree where its own changes are
# absent, so whole-file rewrites stay idempotent.
#   * Fresh install: no state file, full replay, all patches apply.
#   * Upstream pin changed: the base tree changed, full replay.
#   * A patch file changed (same filename, different content): it
#     cannot safely re-run onto a tree holding the old version, so
#     the whole run falls back to a full replay from the pristine
#     upstream tree, as before.
#   * A patch added to the MANIFEST: only the new one runs, onto the
#     cached patched fork, which is exactly the state it would see in
#     a full replay at its turn (all earlier patches applied).
#   * A patch removed from the MANIFEST: it is simply dropped from
#     the list; its changes stay in the cached patched fork (never
#     un-applied).
#   * A NEW patch inserted before an UNCHANGED one, or a reordered
#     MANIFEST: falls back to a full replay.
#   * Fork cache invalidated / tree rebuilt / state missing or
#     corrupt: full replay.
#   * A patch that edits install.sh itself: still works. This patch
#     edits install.sh and apply.sh atomically (temp file + rename),
#     so the running shells keep reading the old inodes, and the
#     patch-105 re-exec fires exactly once, as before. The marker /
#     installer_tree_sha logic (patch 114, pre-patch snapshot) is
#     untouched; this patch does not change what the marker covers.
#   * Any doubt at any step: full replay. The state is an
#     optimisation, never a correctness risk.
#
# General fix, no monitor, hardware, or machine-specific content.
#
# Anchor fix (2026-12-04): edit J originally anchored the hc_summary
# counts change on one contiguous block spanning the `local` line and
# the `_ptotal=0` line. Patch 112 inserts a block between those two
# lines, so the anchor counted 0 on every real machine and 127 failed
# every update. Edit J is now two edits, each anchored on lines 112
# and 113 never touch, matching pristine and post-112 install.sh alike.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh)
# and v2/patches/apply.sh. Both edits are written atomically (temp
# file in the same directory + rename, mode preserved) so the running
# bash keeps reading the old inode, and patch 105's re-exec then runs
# the patched copy once. The re-exec'd run replays the patches once
# more (the state file is only written after the patched fork cache
# is saved, which happens after the re-exec check), then writes the
# state file; the update after this one takes the incremental path.
#
# Standalone: bash v2/patches/127-per-patch-skip-state.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and
#   skipped (partial sim trees); a present file whose anchor is not
#   found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
#
# Sim: patch-127-work/sim.py replays this patch onto a pristine
# install.sh and apply.sh and checks: bash -n clean, idempotent
# second run, the helper functions and fork-cache branches land once,
# the apply.sh skip path lands once, the summary shows the skipped
# count; and the incremental logic itself against mock trees:
# fresh install (all apply), re-run with no changes (all skip),
# one patch appended (only it runs), one patch edited (full replay),
# upstream pin changed (full replay), patch removed (stays in the
# tree, nothing breaks), and the install.sh self-edit + re-exec path
# still works.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "127-per-patch-skip-state.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "127-per-patch-skip-state.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. install.sh: helper functions + fork cache check + state writes
#        + apply.sh invocation + patch guard comment + hc_summary ---
step "Adding the per-patch skip state to install.sh (patch 127)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 127 install.sh edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]
rel = "install.sh"
path = os.path.join(install_dir, rel)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in installer dir, cannot add the per-patch skip state" % rel)


def _once(s, marker, anchor, replacement, what):
    """Insert replacement at anchor (count must be exactly 1), unless
    marker is already present (idempotent re-run). Returns new s."""
    if marker in s:
        print("%s: already present, skipping" % what)
        return s
    if s.count(anchor) != 1:
        _die("%s: anchor not found exactly once (count %d)" % (what, s.count(anchor)))
    return s.replace(anchor, replacement, 1)


HELPERS = r'''# Per-patch skip state (patch 127): the patch fingerprint is all-or-
# nothing, so one new patch forced a replay of all 116 patches against
# the pristine upstream tree, 92 of them doing work every update for no
# change (2026-12-04, Devi). This records, per patch, the file hash
# that was last applied to the cached patched fork, so a re-run can
# skip the unchanged ones and run only the new ones onto the cached
# patched fork. The state file lives OUTSIDE the git tree (XDG state
# dir), so it never dirties the checkout and never fights git sync.
# Safety: a patch only ever runs on a tree where its own changes are
# absent. A NEW patch (appended) runs onto the cached patched fork,
# which is exactly the state it would see in a full replay at its
# turn (all earlier patches applied). An UNCHANGED patch never runs.
# A CHANGED patch (same filename, different content) can NOT safely
# re-run onto a tree holding the old version, so it forces a full
# replay from the pristine upstream tree, as before. A removed patch
# is simply dropped from the list; its changes stay in the cached
# patched fork (never un-applied). Any doubt (missing/corrupt state,
# pin changed, reordered MANIFEST, a NEW patch before an UNCHANGED
# one, cached fork invalid) falls back to a full replay.
_patch_state_file() {
  printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/patch-state"
}
# _patch_skip_decide: set _PATCH_SKIP_MODE (full|incremental),
# _PATCH_SKIP_FILE (incremental only: filenames to skip, one per
# line), _PATCH_NEW_COUNT (incremental only: patches that will run).
# Never dies; on any doubt it leaves the mode at full.
_patch_skip_decide() {
  _PATCH_SKIP_MODE="full"
  _PATCH_SKIP_FILE=""
  _PATCH_NEW_COUNT=0
  local _state _cur _skip _ord _names _changed _seen_new _s _n _p
  _state="$(_patch_state_file)"
  [ -f "$_state" ] || return 0
  [ "$(sed -n '1p' "$_state" 2>/dev/null)" = "hexciri-patch-state-v1" ] || return 0
  [ "$(sed -n '2p' "$_state" 2>/dev/null)" = "pin $PINNED_SHA" ] || return 0
  [ -d "$FORK_CACHE_DIR/fork-out/bin" ] || return 0
  [ -f "$FORK_CACHE_DIR/fork-out/bin/hexciri" ] || return 0
  _cur="$(mktemp)" ; _skip="$(mktemp)" ; _ord="$(mktemp)" ; _names="$(mktemp)"
  while IFS= read -r _p || [ -n "$_p" ]; do
    case "$_p" in ''|'#'*) continue ;; esac
    [ -f "$INSTALLER_DIR/patches/$_p" ] || { rm -f "$_cur" "$_skip" "$_ord" "$_names"; return 0; }
    ( cd "$INSTALLER_DIR/patches" && sha256sum "$_p" ) >> "$_cur" 2>/dev/null || { rm -f "$_cur" "$_skip" "$_ord" "$_names"; return 0; }
  done < "$INSTALLER_DIR/patches/MANIFEST"
  tail -n +3 "$_state" 2>/dev/null | awk '{print $2}' > "$_names" 2>/dev/null
  _changed=0; _seen_new=0
  while read -r _s _n; do
    [ -n "$_n" ] || continue
    if grep -qFx "$_s  $_n" "$_state" 2>/dev/null; then
      if [ "$_seen_new" = "1" ]; then _changed=1; break; fi
      printf '%s\n' "$_n" >> "$_skip"
    elif grep -qxF "$_n" "$_names" 2>/dev/null; then
      _changed=1; break
    else
      _seen_new=1
      _PATCH_NEW_COUNT=$((_PATCH_NEW_COUNT + 1))
    fi
  done < "$_cur"
  rm -f "$_cur" "$_names"
  if [ "$_changed" = "1" ]; then rm -f "$_skip" "$_ord"; return 0; fi
  tail -n +3 "$_state" 2>/dev/null | while read -r _s _n; do
    [ -n "$_n" ] || continue
    if grep -qxF "$_n" "$_skip" 2>/dev/null; then printf '%s\n' "$_n"; fi
  done > "$_ord" 2>/dev/null
  if ! cmp -s "$_skip" "$_ord"; then rm -f "$_skip" "$_ord"; return 0; fi
  rm -f "$_ord"
  _PATCH_SKIP_MODE="incremental"
  _PATCH_SKIP_FILE="$_skip"
  return 0
}
# _write_patch_state: record the current pin + patch list to the state
# file (atomic temp + rename). Only call after the patched fork cache
# is saved, or when SKIP_PATCHES=1 reused a valid cached fork: the
# state describes the cached patched fork, never a tree that was not
# saved. Never dies; a failure just means the next run full-replays.
_write_patch_state() {
  local _state _tmp _p
  _state="$(_patch_state_file)"
  mkdir -p "$(dirname "$_state")" 2>/dev/null || return 0
  _tmp="$(mktemp)" || return 0
  {
    printf '%s\n' "hexciri-patch-state-v1"
    printf 'pin %s\n' "$PINNED_SHA"
    while IFS= read -r _p || [ -n "$_p" ]; do
      case "$_p" in ''|'#'*) continue ;; esac
      [ -f "$INSTALLER_DIR/patches/$_p" ] || continue
      ( cd "$INSTALLER_DIR/patches" && sha256sum "$_p" ) 2>/dev/null || true
    done < "$INSTALLER_DIR/patches/MANIFEST"
  } > "$_tmp" 2>/dev/null || { rm -f "$_tmp"; return 0; }
  mv -f "$_tmp" "$_state" 2>/dev/null || rm -f "$_tmp"
  return 0
}

'''

# Edit A: helpers after fork_fingerprint().
s = _once(
    s,
    "_patch_skip_decide() {",
    " | sha256sum | cut -d' ' -f1\n}\nprovision_fingerprint() {\n",
    " | sha256sum | cut -d' ' -f1\n}\n" + HELPERS + "provision_fingerprint() {\n",
    "install.sh per-patch skip helpers",
)

# Edit B: decide call after the REFORK block, before the upstream cache check.
s = _once(
    s,
    "# Per-patch skip state (patch 127): decide full replay vs incremental",
    'if [ "${REFORK:-0}" = "1" ]; then\n  rm -rf "$FORK_CACHE_DIR"\n  info "Re-fork requested (--refork), fork cache cleared"\nfi\n',
    'if [ "${REFORK:-0}" = "1" ]; then\n  rm -rf "$FORK_CACHE_DIR"\n  info "Re-fork requested (--refork), fork cache cleared"\nfi\n# Per-patch skip state (patch 127): decide full replay vs incremental\n# before the cache branches below choose which tree FORK_OUT gets.\n_patch_skip_decide\n',
    "install.sh skip decide call",
)

# Edit C: upstream branch copies the patched fork when incremental.
s = _once(
    s,
    "reusing cached patched fork, only new patches will run",
    '  SKIP_UPSTREAM=1\n  rm -rf "$FORK_OUT"\n  cp -a "$FORK_CACHE_DIR/upstream-out" "$FORK_OUT"\n  info "Fork cache hit (upstream): Omarchy $PINNED_SHA unchanged, reusing cached upstream fork (no download, no re-copy, no re-rename)"\n',
    '  SKIP_UPSTREAM=1\n  rm -rf "$FORK_OUT"\n  if [ "${_PATCH_SKIP_MODE:-full}" = "incremental" ]; then\n    cp -a "$FORK_CACHE_DIR/fork-out" "$FORK_OUT"\n    info "Fork cache hit (upstream): Omarchy $PINNED_SHA unchanged, reusing cached patched fork, only new patches will run (no download, no re-fork)"\n  else\n    cp -a "$FORK_CACHE_DIR/upstream-out" "$FORK_OUT"\n    info "Fork cache hit (upstream): Omarchy $PINNED_SHA unchanged, reusing cached upstream fork (no download, no re-copy, no re-rename)"\n  fi\n',
    "install.sh incremental upstream copy",
)

# Edit D: upstream-branch bootstrap failure falls back to the upstream
# tree (not the whole cache) when the patched fork is the bad one.
s = _once(
    s,
    "cached patched fork is missing or corrupt, falling back",
    '  if ! bootstrap_ok "$FORK_OUT/default/hypr/bootstrap.lua" || ! hyprlua_ok "$FORK_OUT/default/hypr/hexciri.lua"; then\n    warn "Fork cache invalid: cached upstream tree is missing or corrupt (empty/truncated) default/hypr/bootstrap.lua or hexciri.lua, dropping the cache and full re-forking"\n    rm -rf "$FORK_CACHE_DIR"\n    SKIP_UPSTREAM=0\n  fi\n',
    '  if ! bootstrap_ok "$FORK_OUT/default/hypr/bootstrap.lua" || ! hyprlua_ok "$FORK_OUT/default/hypr/hexciri.lua"; then\n    if [ "${_PATCH_SKIP_MODE:-full}" = "incremental" ]; then\n      warn "Fork cache invalid: cached patched fork is missing or corrupt, falling back to the cached upstream tree and a full patch replay"\n      _PATCH_SKIP_MODE="full"\n      _PATCH_SKIP_FILE=""\n      rm -rf "$FORK_OUT"\n      cp -a "$FORK_CACHE_DIR/upstream-out" "$FORK_OUT" 2>/dev/null || true\n      if ! bootstrap_ok "$FORK_OUT/default/hypr/bootstrap.lua" || ! hyprlua_ok "$FORK_OUT/default/hypr/hexciri.lua"; then\n        warn "Fork cache invalid: cached upstream tree is also missing or corrupt, dropping the cache and full re-forking"\n        rm -rf "$FORK_CACHE_DIR"\n        SKIP_UPSTREAM=0\n      fi\n    else\n      warn "Fork cache invalid: cached upstream tree is missing or corrupt (empty/truncated) default/hypr/bootstrap.lua or hexciri.lua, dropping the cache and full re-forking"\n      rm -rf "$FORK_CACHE_DIR"\n      SKIP_UPSTREAM=0\n    fi\n  fi\n',
    "install.sh incremental bootstrap fallback",
)

# Edit E: patch-cache elif branch handles incremental (and zero-new).
s = _once(
    s,
    "Fork cache hit (incremental):",
    'elif [ "${SKIP_UPSTREAM:-0}" = "1" ]; then\n  info "Fork cache hit (upstream only): patches changed, re-applying fork patches to the cached upstream tree (no download)"\nfi\n',
    'elif [ "${SKIP_UPSTREAM:-0}" = "1" ]; then\n  if [ "${_PATCH_SKIP_MODE:-full}" = "incremental" ] && [ "${_PATCH_NEW_COUNT:-0}" = "0" ]; then\n    SKIP_PATCHES=1\n    SKIP_FORK=1\n    info "Fork cache hit: no new patches (only installer helpers changed), reusing cached fork, no patches to run"\n  elif [ "${_PATCH_SKIP_MODE:-full}" = "incremental" ]; then\n    info "Fork cache hit (incremental): ${_PATCH_NEW_COUNT} new patch(es), only those will run onto the cached patched fork (unchanged patches skipped by per-patch state)"\n  else\n    info "Fork cache hit (upstream only): patches changed, re-applying fork patches to the cached upstream tree (no download)"\n  fi\nfi\n',
    "install.sh incremental patch-cache branch",
)

# Edit F: bootstrap the state file when the patch phase is skipped.
s = _once(
    s,
    "Per-patch skip state (patch 127): when the patch phase is skipped",
    "# END FORK CACHE CHECK\n",
    "# END FORK CACHE CHECK\n# Per-patch skip state (patch 127): when the patch phase is skipped\n# (cached fork reused), make sure the state file exists and matches,\n# so the next run with a new patch can take the incremental path\n# instead of a full replay. Only when the cached fork was actually\n# reused (SKIP_PATCHES=1); the state describes that fork.\nif [ \"${SKIP_PATCHES:-0}\" = \"1\" ]; then\n  _write_patch_state\nfi\n",
    "install.sh state bootstrap on skip",
)

# Edit G: record the state after the patched fork cache is saved.
s = _once(
    s,
    "Per-patch skip state (patch 127): record the state after the fork cache save",
    '    printf \'%s\\n\' "$PATCH_FP" > "$FORK_CACHE_DIR/patch-fingerprint"\n    [ -n "${FORK_FP:-}" ] && printf \'%s\\n\' "$FORK_FP" > "$FORK_CACHE_DIR/fork-fingerprint"\n',
    '    printf \'%s\\n\' "$PATCH_FP" > "$FORK_CACHE_DIR/patch-fingerprint"\n    [ -n "${FORK_FP:-}" ] && printf \'%s\\n\' "$FORK_FP" > "$FORK_CACHE_DIR/fork-fingerprint"\n    # Per-patch skip state (patch 127): record the state after the fork cache save.\n    _write_patch_state\n',
    "install.sh state write on fork cache save",
)

# Edit H: pass the skip file to apply.sh.
s = _once(
    s,
    "HEXCIRI_PATCH_SKIP_FILE=",
    'FORK_OUT="$FORK_OUT" HEXCIRI_PATH="$HEXCIRI_PATH" HEXCIRI_REPO_ROOT="$HEXCIRI_REPO_ROOT" INSTALLER_DIR="$INSTALLER_DIR" FORK_LOG="$FORK_LOG" _patch_log="$_patch_log" HEXCIRI_COMPACT="$HEXCIRI_COMPACT" HEXCIRI_TERM_WIDTH="$_HC_TERM_WIDTH" HEXCIRI_PATCH_COUNT_FILE="$HEXCIRI_PATCH_COUNT_FILE" bash "$PATCHES_DIR/apply.sh" "$FORK_OUT"',
    'FORK_OUT="$FORK_OUT" HEXCIRI_PATH="$HEXCIRI_PATH" HEXCIRI_REPO_ROOT="$HEXCIRI_REPO_ROOT" INSTALLER_DIR="$INSTALLER_DIR" FORK_LOG="$FORK_LOG" _patch_log="$_patch_log" HEXCIRI_COMPACT="$HEXCIRI_COMPACT" HEXCIRI_TERM_WIDTH="$_HC_TERM_WIDTH" HEXCIRI_PATCH_COUNT_FILE="$HEXCIRI_PATCH_COUNT_FILE" HEXCIRI_PATCH_SKIP_FILE="${_PATCH_SKIP_FILE:-}" bash "$PATCHES_DIR/apply.sh" "$FORK_OUT"',
    "install.sh skip file to apply.sh",
)

# Edit I: patch guard comment reflects the incremental path.
s = _once(
    s,
    "patch 127: only NEW patches run there",
    '# Patch guard: compat wiring + all fork patches run on the upstream\n# tree (fresh, or restored from the upstream cache). They never run on\n# an already-patched tree, so whole-file rewrites stay idempotent.\n',
    '# Patch guard: compat wiring + all fork patches. They run on the\n# upstream tree (fresh, or restored from the upstream cache) on a\n# full replay, or on the cached patched fork on an incremental run\n# (patch 127: only NEW patches run there, and a patch only ever runs\n# on a tree where its own changes are absent, so whole-file rewrites\n# stay idempotent). They never run on a tree holding their own old\n# version: a CHANGED patch forces a full replay instead.\n',
    "install.sh patch guard comment",
)

# Edit J: hc_summary reads the skipped count and shows it.
# Patch 112 inserts a block between the `local` line and the
# `_ptotal=0` line, so a single contiguous anchor spanning both can
# never match on a real machine (it only matched a pristine
# install.sh, which 127 never sees because 112 runs first). Split
# into two edits, each anchored on lines 112/113 never touch, so
# both match on pristine and on post-112 install.sh alike.
s = _once(
    s,
    "local _ptotal _papplied _pskipped _pstated",
    "  local _ptotal _papplied _pskipped _themes _reboot _title _line\n",
    "  local _ptotal _papplied _pskipped _pstated _themes _reboot _title _line\n",
    "install.sh hc_summary counts local",
)
s = _once(
    s,
    "read -r _ptotal _papplied _pskipped _pstated",
    "  _ptotal=0; _papplied=0; _pskipped=0\n  if [ -f \"${HEXCIRI_PATCH_COUNT_FILE:-/tmp/hexciri-patch-count}\" ]; then\n    read -r _ptotal _papplied _pskipped < \"${HEXCIRI_PATCH_COUNT_FILE:-/tmp/hexciri-patch-count}\" 2>/dev/null || true\n  fi\n",
    "  _ptotal=0; _papplied=0; _pskipped=0; _pstated=0\n  if [ -f \"${HEXCIRI_PATCH_COUNT_FILE:-/tmp/hexciri-patch-count}\" ]; then\n    read -r _ptotal _papplied _pskipped _pstated < \"${HEXCIRI_PATCH_COUNT_FILE:-/tmp/hexciri-patch-count}\" 2>/dev/null || true\n    _pstated=\"${_pstated:-0}\"\n  fi\n",
    "install.sh hc_summary counts",
)
s = _once(
    s,
    "(%s applied, %s already current, %s skipped)",
    "    if [ \"$_papplied\" -gt 0 ] || [ \"$_pskipped\" -gt 0 ]; then\n      printf '  Patches: %s total (%s applied, %s already current)\\n' \"$_ptotal\" \"$_papplied\" \"$_pskipped\"\n    else\n",
    "    if [ \"$_papplied\" -gt 0 ] || [ \"$_pskipped\" -gt 0 ] || [ \"$_pstated\" -gt 0 ]; then\n      if [ \"$_pstated\" -gt 0 ]; then\n        printf '  Patches: %s total (%s applied, %s already current, %s skipped)\\n' \"$_ptotal\" \"$_papplied\" \"$_pskipped\" \"$_pstated\"\n      else\n        printf '  Patches: %s total (%s applied, %s already current)\\n' \"$_ptotal\" \"$_papplied\" \"$_pskipped\"\n      fi\n    else\n",
    "install.sh hc_summary skipped line",
)

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, stat.S_IMODE(os.stat(path).st_mode))
    os.replace(tmp, path)
except OSError as e:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    _die("could not write %s atomically: %s" % (rel, e))

print("patched: install.sh per-patch skip state (patch 127)")
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
printf '%s\n' "$_PY_TEXT" >>"$_patch_log" 2>/dev/null || true
rm -f "$_PY_OUT"
[ "$_PY_RC" = "0" ] || die "patch 127 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
  *already\ present*) CHANGED=0 ;;
esac

if [ "$CHANGED" = "1" ]; then
  info "  per-patch skip: install.sh now records per-patch state and skips unchanged patches (patch 127)"
else
  info "  per-patch skip: install.sh already has the per-patch skip state, skipping"
fi

# --- 2. apply.sh: skip patches listed in HEXCIRI_PATCH_SKIP_FILE ---
step "Adding the per-patch skip path to apply.sh (patch 127)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 127 apply.sh edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]
rel = "patches/apply.sh"
path = os.path.join(install_dir, rel)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in installer dir, cannot add the per-patch skip path" % rel)


def _once(s, marker, anchor, replacement, what):
    if marker in s:
        print("%s: already present, skipping" % what)
        return s
    if s.count(anchor) != 1:
        _die("%s: anchor not found exactly once (count %d)" % (what, s.count(anchor)))
    return s.replace(anchor, replacement, 1)


# Edit 1: the state-skipped counter next to the other counters.
s = _once(
    s,
    "_AP_STATE_SKIPPED=0",
    "_AP_APPLIED=0\n_AP_SKIPPED=0\n",
    "_AP_APPLIED=0\n_AP_SKIPPED=0\n_AP_STATE_SKIPPED=0\n",
    "apply.sh state-skipped counter",
)

# Edit 2: the skip check in the loop, after the file-exists check.
SKIP_CHECK = r'''  # Per-patch skip state (patch 127): install.sh passes
  # HEXCIRI_PATCH_SKIP_FILE with the filenames already applied and
  # unchanged. Those never run; they count as skipped, separate from
  # "already current" (which ran and found nothing to do).
  if [ -n "${HEXCIRI_PATCH_SKIP_FILE:-}" ] && [ -f "$HEXCIRI_PATCH_SKIP_FILE" ] && grep -qxF "$_patch" "$HEXCIRI_PATCH_SKIP_FILE" 2>/dev/null; then
    if [ "$_AP_COMPACT" = "1" ]; then
      _AP_N=$((_AP_N + 1))
      _ap_show "$_patch"
      _AP_STATE_SKIPPED=$((_AP_STATE_SKIPPED + 1))
      printf '[hexciri] patch %s: skipped (unchanged, per-patch state)\n' "$_patch" >> "$_patch_log" 2>/dev/null || true
    else
      printf '[hexciri] patch %s: skipped (unchanged, per-patch state)\n' "$_patch"
    fi
    continue
  fi
'''
s = _once(
    s,
    "Per-patch skip state (patch 127): install.sh passes",
    '  fi\n  if [ "$_AP_COMPACT" = "1" ]; then\n    _AP_N=$((_AP_N + 1))\n    _ap_show "$_patch"\n',
    '  fi\n' + SKIP_CHECK + '  if [ "$_AP_COMPACT" = "1" ]; then\n    _AP_N=$((_AP_N + 1))\n    _ap_show "$_patch"\n',
    "apply.sh skip check",
)

# Edit 3: the count file gains the state-skipped count (4th number).
s = _once(
    s,
    '"$_AP_TOTAL" "$_AP_APPLIED" "$_AP_SKIPPED" "$_AP_STATE_SKIPPED"',
    '  printf \'%s %s %s\\n\' "$_AP_TOTAL" "$_AP_APPLIED" "$_AP_SKIPPED" > "$HEXCIRI_PATCH_COUNT_FILE" 2>/dev/null || true\n',
    '  printf \'%s %s %s %s\\n\' "$_AP_TOTAL" "$_AP_APPLIED" "$_AP_SKIPPED" "$_AP_STATE_SKIPPED" > "$HEXCIRI_PATCH_COUNT_FILE" 2>/dev/null || true\n',
    "apply.sh count file",
)

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".apply.sh.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, stat.S_IMODE(os.stat(path).st_mode))
    os.replace(tmp, path)
except OSError as e:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    _die("could not write %s atomically: %s" % (rel, e))

print("patched: apply.sh per-patch skip path (patch 127)")
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
printf '%s\n' "$_PY_TEXT" >>"$_patch_log" 2>/dev/null || true
rm -f "$_PY_OUT"
[ "$_PY_RC" = "0" ] || die "patch 127 apply.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
  *already\ present*) CHANGED=0 ;;
esac

if [ "$CHANGED" = "1" ]; then
  info "  per-patch skip: apply.sh now skips unchanged patches by state file (patch 127)"
else
  info "  per-patch skip: apply.sh already has the per-patch skip path, skipping"
fi
