#!/usr/bin/env bash
# Hexciri fork patch 140: theme set restarts the shell so the new theme's
# icons take effect.
#
# Root cause (2026-12-04, Devi, dokoz): after `hexciri theme install`
# (which applies the new theme via theme-set) and after any
# `hexciri theme set` / theme-switcher change, the shell never
# restarted, so the bar and menu kept the OLD theme's icons until the
# next manual restart. Themed icons are rendered per-theme and the
# running shell reads them at startup; the theme-set flow reloads
# Hyprland (hyprctl reload) and nudges Noctalia (config-reload) but
# never restarts the Quickshell, so the icons stay stale while the
# colours switch. Confirmed in the live code: upstream
# bin/omarchy-theme-set (651 lines at the pinned commit) contains no
# restart-shell call anywhere; its tail runs the visible commands
# (terminals + hyprctl reload), the hook batch, and the herdr mirror,
# then returns.
#
# This patch adds the restart to FORK_OUT/bin/hexciri-theme-set (the
# renamed upstream script, the one that actually runs), at the very
# end of the theme change, inside the THEME_HEADLESS guard and after
# the herdr mirror line. It reuses the update's mechanism:
# hexciri-restart-shell, the same command the update's "Restarting
# shell" step runs (via hexciri-update-restart). No new mechanism.
# theme install needs no separate edit: upstream theme-install ends
# with `omarchy-theme-set "$THEME_NAME"`, so install flows through
# this restart automatically.
#
# Safety, all best-effort, the theme change never fails on the restart:
# - Skipped when no shell is running (pgrep -x quickshell finds
#   nothing: fresh install, login-time apply), so install/login never
#   hang on the restart's 60s ping wait.
# - Skipped while a theme intro is playing (THEME_INTRO_TOKEN set):
#   the intro reloads Hyprland after playback, a shell restart
#   mid-intro would kill it.
# - A failed restart only warns on stderr ("restart the shell manually
#   (run: hexciri-restart-shell)"), never fails the set.
# - hexciri-restart-shell is resolved via PATH first, then
#   $HEXCIRI_PATH/bin; if it is not found at all, warn instead.
#
# The repo's own theme controller (bin/hexciri-theme) gets the same
# fix as a direct edit in this commit (folded, not a runtime edit, so
# it does not dirty the checkout the way a runtime edit of a repo file
# would), following patch 133: its theme_set() restarts the shell the
# same way, and its theme_install() applies the new theme after a
# successful clone (the live upstream install already does this via
# its trailing theme-set call; the repo controller did not).
#
# General fix, not per-theme: no theme name is hardcoded anywhere.
#
# This patch edits $FORK_OUT/bin/hexciri-theme-set only. It runs after
# the rename (patches run after rewrite_contents), so the anchor
# accepts both the pre-rename (omarchy-...) and post-rename
# (hexciri-...) forms of the herdr-mirror tail.
#
# Standalone: bash v2/patches/140-theme-set-restart-shell.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: theme-restart-work/sim.py builds a mock FORK_OUT carrying the
# renamed upstream theme-set and checks: bash -n clean, idempotent
# second run, the restart block lands once at the end of the
# THEME_HEADLESS block, the pre-rename anchor form also patches, a
# missing anchor dies, a missing file warns and skips, and a harness
# executing the inserted logic with stubbed hexciri-restart-shell /
# pgrep proves the behaviour (restarts when the shell runs, warns
# without failing when the restart fails or the binary is missing,
# skips silently with no shell running and while an intro plays).
# The repo-controller fix is verified by exercising its theme_set /
# theme_install functions in the same sim (bash -n clean, install
# clones then applies, set restarts on success, no restart on a
# failed set or with no shell running).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "140-theme-set-restart-shell.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "140-theme-set-restart-shell.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. FORK_OUT theme-set: restart the shell after a theme change ---
step "Restarting the shell after a theme change (patch 140)"
_TS="$FORK_OUT/bin/hexciri-theme-set"
if [ ! -f "$_TS" ]; then
  warn "  $_TS not in fork output, skipping (partial sim tree)"
else
  _PY_OUT="$(mktemp)"
  python3 - "$_TS" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 140 theme-set edit failed"; }
import re
import sys

path = sys.argv[1]

MARKER = "# Hexciri (patch 140): restart the shell so the new theme's icons take"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot add the shell restart" % path)

if MARKER in s:
    print("theme-set shell restart: already present, skipping")
    sys.exit(0)

# Anchor: the herdr-mirror tail at the very end of the THEME_HEADLESS
# block. Accepts both the pre-rename (omarchy-...) and post-rename
# (hexciri-...) forms; patches run after rewrite_contents, so the live
# file carries the hexciri form. The comment line has no omarchy in it,
# so it anchors the match either way.
TAIL_RE = re.compile(
    r"  # Mirror the theme to herdr machines\. SSH can take a while, so this never holds up the theme change\.\n"
    r"  setsid (?:omarchy|hexciri)-theme-set-herdr-machines >>\"\$HOME/\.local/state/(?:omarchy|hexciri)/theme-set-herdr-machines\.log\" 2>&1 </dev/null &\n"
    r"fi\n"
)

matches = list(TAIL_RE.finditer(s))
if len(matches) != 1:
    _die("theme-set herdr-mirror tail anchor not found exactly once (count %d)" % len(matches))

RESTART = """
  # Hexciri (patch 140): restart the shell so the new theme's icons take
  # effect. Themed icons are rendered per-theme and the running shell
  # reads them at startup, so a theme change otherwise leaves the bar
  # and menu on the old theme's icons until the next restart. Same
  # mechanism as the update's "Restarting shell" step
  # (hexciri-restart-shell). Best-effort: a failed restart only warns,
  # it never fails the theme change. Skipped when no shell is running
  # (fresh install, login) and while a theme intro is playing.
  if [[ -z ${THEME_INTRO_TOKEN:-} ]] && pgrep -x quickshell >/dev/null 2>&1; then
    if command -v hexciri-restart-shell >/dev/null 2>&1; then
      hexciri-restart-shell >/dev/null 2>&1 || echo "hexciri-theme-set: shell restart failed, restart the shell manually (run: hexciri-restart-shell)" >&2
    elif [[ -x ${HEXCIRI_PATH:-/usr/share/hexciri}/bin/hexciri-restart-shell ]]; then
      "${HEXCIRI_PATH:-/usr/share/hexciri}/bin/hexciri-restart-shell" >/dev/null 2>&1 || echo "hexciri-theme-set: shell restart failed, restart the shell manually (run: hexciri-restart-shell)" >&2
    else
      echo "hexciri-theme-set: hexciri-restart-shell not found, restart the shell manually for the new icons" >&2
    fi
  fi
"""

m = matches[0]
# Insert the restart block between the herdr setsid line and the
# closing fi, keeping the matched tail verbatim.
s = s[: m.end() - 3] + RESTART + s[m.end() - 3:]

with open(path, "w", encoding="utf-8") as f:
    f.write(s)

print("patched: theme-set now restarts the shell after a theme change")
PY
  _PY_RC=$?
  _PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
  printf '%s\n' "$_PY_TEXT" >>"$_patch_log" 2>/dev/null || true
  rm -f "$_PY_OUT"
  [ "$_PY_RC" = "0" ] || die "patch 140 theme-set edit failed"
  case "$_PY_TEXT" in
    *patched:*) CHANGED=1 ;;
    *already\ present*) CHANGED=0 ;;
  esac
fi

if [ "$CHANGED" = "1" ]; then
  info "  theme-set: shell now restarts after a theme change so the new icons take effect (patch 140)"
else
  info "  theme-set: shell restart after a theme change already present, skipping"
fi
