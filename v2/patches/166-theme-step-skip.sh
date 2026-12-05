#!/usr/bin/env bash
# Hexciri fork patch 166: do not show or run the theme step when the
# staged theme already matches.
#
# The report (2026-12-04, Devi, dokoz): the theme is "reapplied" every
# update, which is kind of annoying. The skip logic itself was already
# correct: on a re-run, install.sh compares the theme dir's colors.toml
# (shipped dir, or ~/.config/hexciri/themes for a user theme, patch 142)
# against ~/.local/state/hexciri/current/theme/colors.toml, and when
# they match it prints "Theme already applied: ... skipping re-apply"
# and does not run theme-set. That skip fires in practice (log
# 2026-12-04 19:56: "Theme already applied: aqua-daydream (staged
# files match, skipping re-apply)"), and a harness against the real
# install.sh confirms it: matching staged files -> theme-set never
# invoked; differing or missing staged files -> theme-set invoked.
#
# The annoyance was the step itself: `step "Applying theme"` printed
# on every update BEFORE the skip was evaluated, so the progress bar
# showed an "Applying theme" step on every update even when nothing
# was applied. The fix moves the skip evaluation before the step
# header: when the staged theme already matches, the step does not
# run at all -- no progress-bar entry, no theme-set, no shell restart.
# APPLY_THEME is still set in both paths (the SDDM step below reads
# it), and the skip condition itself is unchanged. When the theme
# changed or the staged files are missing/different, the step runs
# exactly as before.
#
# Step-count note: _HC_STEP_TOTAL is grep-counted from the `step "`
# lines in install.sh. This block still contains exactly one
# `step "Applying theme"` line, so the total is unchanged; on a
# skipped run the counter simply lags by one until hc_summary forces
# it to the total at the end (patch 112).
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. The fold (same edits in the
# committed install.sh) is what makes it persist: patch 126's git_sync
# restore reverts install.sh to the committed version on every update,
# and patch 127's skip state means this patch does not re-run, so
# without the fold the fix would last exactly one update.
#
# Standalone: bash v2/patches/166-theme-step-skip.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from the installer dir is warned
#   and skipped (partial sim trees); a present file whose anchor is
#   not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
#
# Sim: theme-step-skip-work/sim.py replays this patch onto the real
# install.sh and checks: bash -n clean, idempotent second run, the
# edit lands exactly once and nothing else changes, the step count
# stays 68, and the patched theme-step block behaves correctly in a
# bash harness with mock theme dirs (matching staged files -> no
# step header and no theme-set call; differing staged files -> step
# header and theme-set call; missing staged files -> step header and
# theme-set call; no current theme -> default theme applied).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "166-theme-step-skip.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "166-theme-step-skip.sh: $1" >&2; exit 1; }
CHANGED=0

# --- install.sh: evaluate the theme skip before the step header ---
step "Skipping the theme step when the staged theme already matches (patch 166)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 166 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot skip the theme step" % rel)

OLD = """# --- Apply a theme: CURRENT theme on a re-run, default only on fresh ---
# This was the theme reset: every re-run applied the FIRST theme dir
# alphabetically, wiping the user's chosen theme, staged colors.toml,
# GTK mode and SDDM background. On a re-run, re-applying the current
# theme regenerates the staged files from the same theme (safe, and
# needed after the /usr/share tree was replaced), without changing it.
# Fresh install: no current theme yet, pick the first dir as before.
step "Applying theme"
DEFAULT_THEME=""
THEME_DIRS=("$HEXCIRI_PATH"/themes/*/)
if [ "${#THEME_DIRS[@]}" -ge 1 ] && [ -d "${THEME_DIRS[0]}" ]; then
  DEFAULT_THEME="$(basename "${THEME_DIRS[0]}")"
fi
APPLY_THEME="$DEFAULT_THEME"
if [ "${IS_RERUN:-0}" = "1" ]; then
  if _cur="$(current_theme_name)"; then
    APPLY_THEME="$_cur"
    info "Re-run: keeping your theme: $APPLY_THEME (not the default $DEFAULT_THEME)"
  else
    info "Re-run: no current theme found, falling back to default: $DEFAULT_THEME"
  fi
else
  info "Default theme: $DEFAULT_THEME"
fi
unset _cur
# APPLY_THEME is deliberately NOT unset: the SDDM step below reads it as
# the applied (current on re-run, default on fresh) theme for its background.
# Skip the re-apply when the staged theme already matches: theme-set
# regenerates staged files, and running it on every re-run is how a
# hand-tweaked staged file (or a theme switch made after install) got
# stomped. Only re-apply when the theme changed or the staged files
# are missing/different.
_theme_skip=0
if [ "${IS_RERUN:-0}" = "1" ] && [ -n "$APPLY_THEME" ] && [ -f "$HOME/.local/state/hexciri/current/theme.name" ] && [ "$(cat "$HOME/.local/state/hexciri/current/theme.name" 2>/dev/null | tr -d '[:space:]')" = "$APPLY_THEME" ] && { cmp -s "$HEXCIRI_PATH/themes/$APPLY_THEME/colors.toml" "$HOME/.local/state/hexciri/current/theme/colors.toml" 2>/dev/null || cmp -s "$HOME/.config/hexciri/themes/$APPLY_THEME/colors.toml" "$HOME/.local/state/hexciri/current/theme/colors.toml" 2>/dev/null; }; then
  _theme_skip=1
fi
if [ "$_theme_skip" = "1" ]; then
  info "Theme already applied: $APPLY_THEME (staged files match, skipping re-apply)"
elif [ -n "$APPLY_THEME" ]; then
  if [ -x "$HEXCIRI_PATH/bin/hexciri-theme-set" ]; then
    if "$HEXCIRI_PATH/bin/hexciri-theme-set" "$APPLY_THEME"; then
      info "Theme applied: $APPLY_THEME"
    else
      warn "hexciri-theme-set $APPLY_THEME failed, not fatal. Set a theme after reboot: hexciri-theme-set <theme>"
    fi
  else
    warn "hexciri-theme-set not found, skipping theme apply. Set a theme after reboot."
  fi
else
  warn "No themes found to apply, skipping theme apply."
fi
unset _theme_skip
"""

NEW = """# --- Apply a theme: CURRENT theme on a re-run, default only on fresh ---
# This was the theme reset: every re-run applied the FIRST theme dir
# alphabetically, wiping the user's chosen theme, staged colors.toml,
# GTK mode and SDDM background. On a re-run, re-applying the current
# theme regenerates the staged files from the same theme (safe, and
# needed after the /usr/share tree was replaced), without changing it.
# Fresh install: no current theme yet, pick the first dir as before.
# The skip is evaluated BEFORE the step header (patch 166, 2026-12-04):
# when the staged theme already matches, the step does not run at all --
# no progress-bar entry, no theme-set, no shell restart. The step used
# to print "Applying theme" on every update even when it skipped
# internally, which read as a re-apply every update. APPLY_THEME is
# still set in both paths: the SDDM step below reads it.
DEFAULT_THEME=""
THEME_DIRS=("$HEXCIRI_PATH"/themes/*/)
if [ "${#THEME_DIRS[@]}" -ge 1 ] && [ -d "${THEME_DIRS[0]}" ]; then
  DEFAULT_THEME="$(basename "${THEME_DIRS[0]}")"
fi
APPLY_THEME="$DEFAULT_THEME"
if [ "${IS_RERUN:-0}" = "1" ]; then
  if _cur="$(current_theme_name)"; then
    APPLY_THEME="$_cur"
    info "Re-run: keeping your theme: $APPLY_THEME (not the default $DEFAULT_THEME)"
  else
    info "Re-run: no current theme found, falling back to default: $DEFAULT_THEME"
  fi
else
  info "Default theme: $DEFAULT_THEME"
fi
unset _cur
# APPLY_THEME is deliberately NOT unset: the SDDM step below reads it as
# the applied (current on re-run, default on fresh) theme for its background.
# Skip the re-apply when the staged theme already matches: theme-set
# regenerates staged files, and running it on every re-run is how a
# hand-tweaked staged file (or a theme switch made after install) got
# stomped. Only re-apply when the theme changed or the staged files
# are missing/different.
_theme_skip=0
if [ "${IS_RERUN:-0}" = "1" ] && [ -n "$APPLY_THEME" ] && [ -f "$HOME/.local/state/hexciri/current/theme.name" ] && [ "$(cat "$HOME/.local/state/hexciri/current/theme.name" 2>/dev/null | tr -d '[:space:]')" = "$APPLY_THEME" ] && { cmp -s "$HEXCIRI_PATH/themes/$APPLY_THEME/colors.toml" "$HOME/.local/state/hexciri/current/theme/colors.toml" 2>/dev/null || cmp -s "$HOME/.config/hexciri/themes/$APPLY_THEME/colors.toml" "$HOME/.local/state/hexciri/current/theme/colors.toml" 2>/dev/null; }; then
  _theme_skip=1
fi
if [ "$_theme_skip" = "1" ]; then
  info "Theme already applied: $APPLY_THEME (staged files match, skipping re-apply)"
else
  step "Applying theme"
  if [ -n "$APPLY_THEME" ]; then
    if [ -x "$HEXCIRI_PATH/bin/hexciri-theme-set" ]; then
      if "$HEXCIRI_PATH/bin/hexciri-theme-set" "$APPLY_THEME"; then
        info "Theme applied: $APPLY_THEME"
      else
        warn "hexciri-theme-set $APPLY_THEME failed, not fatal. Set a theme after reboot: hexciri-theme-set <theme>"
      fi
    else
      warn "hexciri-theme-set not found, skipping theme apply. Set a theme after reboot."
    fi
  else
    warn "No themes found to apply, skipping theme apply."
  fi
fi
unset _theme_skip
"""

if NEW.splitlines()[10] in s and OLD not in s:
    print("install.sh theme step: skip-before-step already present, skipping")
else:
    if s.count(OLD) != 1:
        _die("theme step anchor not found exactly once in %s (count %d)" % (rel, s.count(OLD)))
    s = s.replace(OLD, NEW, 1)
    print("patched: install.sh theme step evaluates the skip before the step header (patch 166)")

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
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 166 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

info "  theme-step-skip: the theme step no longer shows or runs when the staged theme already matches"

[ "$CHANGED" = "1" ] || info "  theme-step-skip: already present, skipping"
