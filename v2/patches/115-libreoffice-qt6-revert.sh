#!/usr/bin/env bash
# Hexciri fork patch 115: revert the LibreOffice Qt6 VCL backend
# (upstream PR #21208, 2026-12-04).
# Upstream: https://github.com/omacom/omarchy/pull/21208
# Verified against the PR's actual diff (commit d85161a, "Revert \"Use
# Qt6 VCL backend for LibreOffice (#20391)\""): a 3-line deletion in
# default/hypr/envs.lua, nothing else.
#
# Why the revert: exporting SAL_USE_VCLPLUGIN=qt6 to the whole session
# makes every LibreOffice --headless run abort when no display is
# reachable. LibreOffice only picks its display-free svp backend when
# the variable is empty, and the qt6 plugin calls qFatal without a
# display instead of falling back. autostart's
# dbus-update-activation-environment also copies it into systemd user
# services and timers, which is where headless conversions usually
# run. Fixes upstream #21154.
#
# This CONFLICTS with fork patch 70, which ported the original Qt6 env
# line (upstream #20391). Patch 70 inserted 3 lines after the
# XDG_SESSION_TYPE anchor in default/hypr/envs.lua: a blank line, the
# comment, and the hl.env("SAL_USE_VCLPLUGIN", "qt6") line. The
# upstream revert removes the comment, the env line, and the blank
# line after it, restoring the pre-#20391 layout. This patch removes
# exactly those 3 lines, so the file ends up byte-identical to the
# pinned upstream envs.lua (pin 94a8c3c predates #20391, so patch 70
# was the only source of the line in the fork).
#
# This patch edits FORK_OUT/default/hypr/envs.lua. The edit is written
# atomically (temp file in the same directory + rename, mode
# preserved), like patch 112 does for install.sh. On a tree that never
# had the line (patch 70 never ran, or this patch already ran) it is a
# no-op. A present line whose surrounding lines drifted dies loud, so
# a real upstream drift fails instead of shipping half-reverted.
#
# Standalone: bash v2/patches/115-libreoffice-qt6-revert.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-reverted tree prints "already absent, skipping" and
#   changes nothing.
#
# Sim: headline-ports-work/patch-115/sim.py replays this patch onto a
# FORK_OUT built from the pinned upstream envs.lua with patch 70
# applied, and checks the result is byte-identical to the pinned
# envs.lua, the env line is gone, a second run is a no-op, and a
# pristine tree (patch 70 never ran) is untouched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "115-libreoffice-qt6-revert.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "115-libreoffice-qt6-revert.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. Remove the SAL_USE_VCLPLUGIN=qt6 block from default/hypr/envs.lua ---
# Upstream #21208 deletes the comment, the env line, and the blank line
# after it (3 lines). Patch 70 inserted blank + comment + env line after
# the XDG_SESSION_TYPE anchor, ahead of the original blank line, so the
# post-70 layout is anchor, blank, comment, env, blank, screen-sharing
# comment. Deleting comment + env + following blank restores the
# pre-70 layout: anchor, blank, screen-sharing comment.
step "Reverting the LibreOffice Qt6 VCL backend (upstream #21208)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 115 envs edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/envs.lua"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


ANCHOR = 'hl.env("XDG_SESSION_TYPE", "wayland")'
COMMENT = "-- Use LibreOffice's Qt6 VCL backend so it follows qtengine theming and starts ~25-30% faster than gtk3."
MARKER = 'hl.env("SAL_USE_VCLPLUGIN", "qt6")'
NEXT = "-- Allow better support for screen sharing (Google Meet, Discord, etc)."

try:
    with open(target, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if MARKER not in lines:
    print("envs: LibreOffice Qt6 backend already absent, skipping")
    sys.exit(0)
if lines.count(MARKER) != 1:
    _die("SAL_USE_VCLPLUGIN line occurs %d times, want exactly 1" % lines.count(MARKER))
i = lines.index(MARKER)
# The line before the env line must be the patch-70 comment, the line
# before that the blank after the anchor, the line after the env line
# a blank, and the one after that the screen-sharing comment. Anything
# else means the live file drifted; die loud instead of guessing.
if i < 2 or lines[i - 1] != COMMENT:
    _die("line before the SAL_USE_VCLPLUGIN line is not the patch 70 comment, live file drifted")
if lines[i - 2] != "":
    _die("line two above the SAL_USE_VCLPLUGIN line is not blank, live file drifted")
if i + 2 >= len(lines) or lines[i + 1] != "":
    _die("line after the SAL_USE_VCLPLUGIN line is not blank, live file drifted")
if lines[i + 2] != NEXT:
    _die("line two below the SAL_USE_VCLPLUGIN line is not the screen-sharing comment, live file drifted")
# Delete comment + env line + following blank (the 3 lines upstream #21208 removes).
del lines[i - 1:i + 2]
print("patched: LibreOffice Qt6 VCL backend removed from default/hypr/envs.lua")

# --- validation: the env line and its comment are gone, anchors intact.
if MARKER in lines:
    _die("SAL_USE_VCLPLUGIN line still present after edit")
if COMMENT in lines:
    _die("LibreOffice Qt6 comment still present after edit")
if lines.count(ANCHOR) != 1:
    _die("XDG_SESSION_TYPE anchor occurs %d times after edit" % lines.count(ANCHOR))
if lines.count(NEXT) != 1:
    _die("screen-sharing comment occurs %d times after edit" % lines.count(NEXT))
j = lines.index(ANCHOR)
if j + 2 >= len(lines) or lines[j + 1] != "" or lines[j + 2] != NEXT:
    _die("layout after the XDG_SESSION_TYPE anchor is not blank + screen-sharing comment after edit")
print("envs validates (%d lines)" % len(lines))

# Atomic write: temp file in the same directory + rename, mode preserved.
mode = stat.S_IMODE(os.stat(target).st_mode)
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(target), prefix=".envs.lua.115.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    os.chmod(tmp, mode)
    os.replace(tmp, target)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: env line and comment gone, anchors intact ---
[ "$(grep -cF 'hl.env("SAL_USE_VCLPLUGIN", "qt6")' "$FORK_OUT/default/hypr/envs.lua" || true)" = "0" ] || die "envs.lua still contains the SAL_USE_VCLPLUGIN line after the patch 115 edit"
[ "$(grep -cF "Use LibreOffice's Qt6 VCL backend" "$FORK_OUT/default/hypr/envs.lua" || true)" = "0" ] || die "envs.lua still contains the LibreOffice Qt6 comment after the patch 115 edit"
[ "$(grep -cF 'hl.env("XDG_SESSION_TYPE", "wayland")' "$FORK_OUT/default/hypr/envs.lua")" = "1" ] || die "envs.lua lost the XDG_SESSION_TYPE anchor"
grep -qF -- "-- Allow better support for screen sharing (Google Meet, Discord, etc)." "$FORK_OUT/default/hypr/envs.lua" || die "envs.lua lost the screen-sharing comment"

printf 'libreoffice qt6 revert patch: %d envs edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 115: LibreOffice Qt6 VCL backend reverted (upstream #21208); headless runs no longer abort"
