#!/usr/bin/env bash
# Hexciri fork patch 133: theme install strips omarchy- and hexciri- prefixes.
#
# Root cause (2026-12-04, Devi, dokoz): installing
# https://github.com/OldJobobo/omarchy-aqua-daydream-theme via
# `hexciri theme install` installed it as `omarchy-aqua-daydream`
# instead of `aqua-daydream`. Upstream Omarchy strips the prefix with
#   THEME_NAME=$(basename -- "$REPO_PATH" .git | sed -E 's/^omarchy-//; s/-theme$//' ...)
# but the Hexciri fork rename (omarchy- -> hexciri-) rewrote that sed to
#   sed -E 's/^hexciri-//; s/-theme$//'
# so the installed script only strips `hexciri-`, never `omarchy-`. An
# `omarchy-<name>-theme` repo therefore keeps its `omarchy-` prefix
# (and only loses the `-theme` suffix).
#
# This patch fixes the FORK_OUT bin/hexciri-theme-install (the renamed
# upstream script, the one that actually runs) to strip BOTH prefixes
# and the -theme suffix, so any repo named omarchy-<name>-theme,
# hexciri-<name>-theme, omarchy-<name> or hexciri-<name> installs as
# <name>. A plain <name> repo is left as-is. The repo's own theme
# controller (bin/hexciri-theme) gets the same fix as a direct edit in
# this commit (folded, not a runtime edit, so it does not dirty the
# checkout the way a runtime edit of a repo file would).
#
# Existing installs under a prefixed name are left alone (only new
# installs get the stripped name); renaming a live theme dir could break
# the currently applied theme, and the theme name is recorded in
# ~/.local/state/hexciri/current/theme.name. Reinstall the theme or
# rename its directory by hand to get the clean name.
#
# General fix, not per-theme: no theme name is hardcoded anywhere.
#
# This patch edits $FORK_OUT/bin/hexciri-theme-install only. It runs
# after the rename (patches run after rewrite_contents), so the file it
# sees carries the renamed `s/^hexciri-//` sed; it also accepts the
# pre-rename `s/^omarchy-//` form in case the ordering ever changes.
#
# Standalone: bash v2/patches/133-theme-install-strip-prefixes.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Sim: theme-install-strip-work/sim.py replays this patch onto a mock
# FORK_OUT carrying the renamed upstream theme-install and checks:
# bash -n clean, idempotent second run, the sed now strips both
# prefixes; and the name derivation for omarchy-aqua-daydream-theme,
# hexciri-foo-theme, omarchy-foo, hexciri-foo and plain-name repos, plus
# a .git URL. The repo-controller fix (bin/hexciri-theme) is verified by
# exercising its name-derivation logic in the same sim.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "133-theme-install-strip-prefixes.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "133-theme-install-strip-prefixes.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. FORK_OUT theme-install: strip both omarchy- and hexciri- ---
step "Stripping omarchy- and hexciri- prefixes in theme-install (patch 133)"
_TI="$FORK_OUT/bin/hexciri-theme-install"
if [ ! -f "$_TI" ]; then
  warn "  $_TI not in fork output, skipping (partial sim tree)"
else
  _PY_OUT="$(mktemp)"
  python3 - "$_TI" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 133 theme-install edit failed"; }
import sys

path = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot patch theme-install" % path)

FIXED = "s/^(omarchy|hexciri)-//; s/-theme$//"
if FIXED in s:
    print("theme-install prefix strip: already present, skipping")
    sys.exit(0)

# Post-rename form (patches run after rewrite_contents): the rename
# turned upstream s/^omarchy-// into s/^hexciri-//.
RENAMED = "s/^hexciri-//; s/-theme$//"
# Pre-rename form (upstream as shipped), accepted in case ordering changes.
ORIG = "s/^omarchy-//; s/-theme$//"

if s.count(RENAMED) == 1:
    s = s.replace(RENAMED, FIXED, 1)
    print("patched: theme-install now strips omarchy- and hexciri- prefixes")
elif s.count(ORIG) == 1:
    s = s.replace(ORIG, FIXED, 1)
    print("patched: theme-install now strips omarchy- and hexciri- prefixes (pre-rename form)")
else:
    _die("theme-install strip anchor not found exactly once (renamed count %d, original count %d): expected the THEME_NAME sed" % (s.count(RENAMED), s.count(ORIG)))

if s.count(FIXED) != 1:
    _die("theme-install patched strip occurs %d times after the edit, want exactly 1" % s.count(FIXED))

with open(path, "w", encoding="utf-8") as f:
    f.write(s)
PY
  cat "$_PY_OUT"
  if grep -q "^patched:" "$_PY_OUT"; then
    CHANGED=1
  fi
  rm -f "$_PY_OUT"
fi
unset _TI _PY_OUT

if [ "$CHANGED" = "1" ]; then
  info "theme-install prefix strip patch: 1 file edit applied"
else
  info "theme-install prefix strip patch: 0 file edits applied"
fi
