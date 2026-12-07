#!/usr/bin/env bash
# Hexciri fork patch 81: Intel HWP dynamic boost (upstream PR #20377).
#
# What it does (PR behavior, unchanged): a tmpfiles drop-in writes 1 to
# /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost at boot, so Intel
# HWP raises frequency immediately on I/O wakeups for snappier interactive
# bursts under the powersave governor (including balanced mode). Boot-only
# (w!), so a manual override sticks until reboot. Fully general and a
# silent no-op on AMD, ARM, and older Intel CPUs: the sysfs node simply
# does not exist there.
#
# Fork adaptations:
# - Renamed omarchy-intel-hwp-boost.conf -> hexciri-intel-hwp-boost.conf.
# - The drop-in is staged under FORK_OUT/etc/ like patches 62/63/65, and
#   patch 79's placement section in v2/install.sh is extended (not
#   globbed: patch 79 uses an explicit per-file list) with one place line
#   plus a tmpfiles --create --boot activation, gated on the node existing
#   and on the conf having changed OR the live value still not being 1
#   (patch 80's OR pattern: a previous run that placed the conf but failed
#   the tmpfiles call still gets the boost on the next update).
# - Skipped from the PR: default/settings-runtime-profile doc hunk (that
#   file is not copied into FORK_OUT by install.sh or fork-shell.sh, so
#   the hunk has no landing) and migrations/1795756159.sh (the fork has
#   no migrations/ dir and no migrations runner, per patch 62's notes).
#   The placement step's tmpfiles --create IS the immediate apply the
#   migration did, and the node-exists guard is its [[ -r $boost ]] check.
#
# (Was: required patch 79's placement section in v2/install.sh.
# Folded 2026-12-03: the placement step is committed install.sh text
# now, so this patch no longer touches install.sh at all.)
#
# Standalone: bash v2/patches/81-hwp-dynamic-boost.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
# 2026-12-03 installer consolidation: the v2/install.sh edit this patch
# used to make is folded into the committed v2/install.sh. This patch
# now only does its FORK_OUT / other-file work and no longer writes
# install.sh.
#

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "81-hwp-dynamic-boost.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "81-hwp-dynamic-boost.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}

# --- 1. Stage the tmpfiles drop-in (upstream PR #20377, renamed) ---
step "Staging Intel HWP dynamic-boost tmpfiles drop-in"
install_new_file "etc/tmpfiles.d/hexciri-intel-hwp-boost.conf" 644 <<'HEXCIRI_EOF_HWP_CONF'
# Boost Intel HWP frequency immediately on I/O wakeups for snappier interactive
# bursts under the powersave governor (including balanced mode). Boot-only
# (w!), so manual overrides stick until reboot, and a silent no-op on systems
# without Intel HWP (AMD, ARM, older Intel CPUs).
w! /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost - - - - 1
HEXCIRI_EOF_HWP_CONF

# --- validation: the staged drop-in must carry its w! line, no upstream names ---
grep -q '^w! /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost - - - - 1$' "$FORK_OUT/etc/tmpfiles.d/hexciri-intel-hwp-boost.conf" || die "HWP tmpfiles conf lost its w! line"
if grep -r 'omarchy' "$FORK_OUT/etc/tmpfiles.d/hexciri-intel-hwp-boost.conf" 2>/dev/null; then
  die "upstream 'omarchy' reference survived in the staged HWP drop-in"
fi

printf 'hwp dynamic boost patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 81: Intel HWP dynamic boost staged + placed (PR #20377; silent no-op on AMD/non-HWP)"
