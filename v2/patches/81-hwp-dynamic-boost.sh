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
# Requires patch 79's placement section to already be present in
# v2/install.sh at apply time (apply.sh runs patches in numeric order,
# so 79 runs first). If its anchors are missing, this patch dies loudly
# rather than silently doing nothing.
#
# Standalone: bash v2/patches/81-hwp-dynamic-boost.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.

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

# --- 2. Extend patch 79's placement step with the HWP file + activation ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern).
step "Adding Intel HWP boost to the placement step"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 81 install.sh edit failed"; }
import sys

repo = sys.argv[1]
installer = repo + "/v2/install.sh"

MARKER = 'place_staged_system_file "etc/tmpfiles.d/hexciri-intel-hwp-boost.conf"'
PLACEMENT_MARKER = "# --- Place staged system configs (patches 38, 39, 48, 55, 62, 63, 64, 65) ---"
POWER_PLACE = 'place_staged_system_file "etc/tmpfiles.d/hexciri-power-profiles.conf" "$_SYSROOT/etc/tmpfiles.d/hexciri-power-profiles.conf" 644 _POWER_CHANGED'
POWER_FLAG = "_POWER_CHANGED=0\n"
POWER_ACTIVATE = ('if [ "$_POWER_CHANGED" = "1" ]; then\n'
                  '  sudo systemd-tmpfiles --create "$_SYSROOT/etc/tmpfiles.d/hexciri-power-profiles.conf" 2>/dev/null && info "Applied power-profiles tmpfiles seed" || warn "could not apply the power-profiles tmpfiles conf"\n'
                  'fi\n')
UNSET_OLD = " _POWER_CHANGED _USER_CHANGED _OOMD_RESTART"
UNSET_NEW = " _POWER_CHANGED _HWP_CHANGED _USER_CHANGED _OOMD_RESTART"

PLACE_LINE = ('# Patch 81: Intel HWP dynamic boost (PR #20377). Boot-only tmpfiles\n'
              '# write of 1 to hwp_dynamic_boost; a silent no-op where the sysfs\n'
              '# node does not exist (AMD, ARM, older Intel).\n'
              'place_staged_system_file "etc/tmpfiles.d/hexciri-intel-hwp-boost.conf" "$_SYSROOT/etc/tmpfiles.d/hexciri-intel-hwp-boost.conf" 644 _HWP_CHANGED\n')

ACTIVATE_BLOCK = ('# Intel HWP dynamic boost: apply when the conf changed, or when the\n'
                  '# live value is still not 1 (patch 80\'s OR pattern: a previous run\n'
                  '# that placed the conf but failed the tmpfiles call still gets the\n'
                  '# boost on the next update). The node-exists check is upstream\'s\n'
                  '# migration guard ([[ -r $boost ]] || exit 0): without the node\n'
                  '# this is a silent no-op, never an error. HEXCIRI_SYSROOT prefixes\n'
                  '# the node so a fake root works in the sim; unset in normal use,\n'
                  '# so this reads the live /sys node.\n'
                  'if [ -r "$_SYSROOT/sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost" ] && { [ "$_HWP_CHANGED" = "1" ] || [ "$(cat "$_SYSROOT/sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost" 2>/dev/null)" != "1" ]; }; then\n'
                  '  sudo /usr/bin/systemd-tmpfiles --create --boot "$_SYSROOT/etc/tmpfiles.d/hexciri-intel-hwp-boost.conf" 2>/dev/null && info "Applied Intel HWP dynamic boost (hwp_dynamic_boost=1)" || warn "could not apply the HWP boost tmpfiles conf, it applies at the next boot"\n'
                  'fi\n')


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)

def _write_atomic(path, text):
    # Patch 105: atomic write (temp file in the same dir + os.replace).
    # A truncate-and-rewrite of v2/install.sh while bash is executing it
    # invalidates bash's file offset and crashes the running installer
    # (Dec 1 2026 laptop update + Dec 3 2026 fresh bootstrap both died at
    # the menu-jsonc heredoc, install.sh line 3288). os.replace swaps the
    # inode instead, so the running bash keeps reading the old, consistent
    # inode; install.sh re-execs itself after the patch phase to pick the
    # new code up. The target's mode is preserved on the new inode.
    import os
    import tempfile
    _dir = os.path.dirname(path) or "."
    _fd, _tmp = tempfile.mkstemp(dir=_dir, prefix=".hexciri-atomic-")
    try:
        with os.fdopen(_fd, "w") as _f:
            _f.write(text)
            _f.flush()
            os.fsync(_f.fileno())
        os.chmod(_tmp, os.stat(path).st_mode & 0o7777)
        os.replace(_tmp, path)
    except BaseException:
        try:
            os.unlink(_tmp)
        except OSError:
            pass
        raise


def _validate(text, where):
    if text.count(MARKER) != 1:
        _die('HWP place line occurs %d times in %s, want exactly 1' % (text.count(MARKER), where))
    if text.count(POWER_PLACE) != 1:
        _die('power-profiles place line occurs %d times in %s, want exactly 1' % (text.count(POWER_PLACE), where))
    if text.count("_HWP_CHANGED=0\n") != 1:
        _die('_HWP_CHANGED flag declaration occurs %d times in %s, want exactly 1' % (text.count("_HWP_CHANGED=0\n"), where))
    if text.count("Applied Intel HWP dynamic boost (hwp_dynamic_boost=1)") != 1:
        _die('HWP activation info line occurs %d times in %s, want exactly 1' % (text.count("Applied Intel HWP dynamic boost (hwp_dynamic_boost=1)"), where))
    if text.count(PLACEMENT_MARKER) != 1:
        _die('placement-step marker occurs %d times in %s, want exactly 1' % (text.count(PLACEMENT_MARKER), where))
    if UNSET_NEW not in text:
        _die('placement-step unset line lacks _HWP_CHANGED (%s)' % where)


try:
    with open(installer) as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in repo, cannot add the HWP boost placement" % installer)

if MARKER in raw:
    print("install.sh HWP boost placement already present, skipping")
else:
    for anchor, name in ((POWER_PLACE, "power-profiles place line"),
                         (POWER_FLAG, "power flag declaration"),
                         (POWER_ACTIVATE, "power-profiles activation block"),
                         (UNSET_OLD, "placement-step unset line")):
        if raw.count(anchor) != 1:
            _die('%s occurs %d times, want exactly 1 (patch 79 placement step not applied?)' % (name, raw.count(anchor)))
    raw = raw.replace(POWER_PLACE, POWER_PLACE + "\n" + PLACE_LINE, 1)
    raw = raw.replace(POWER_FLAG, POWER_FLAG + "_HWP_CHANGED=0\n", 1)
    raw = raw.replace(POWER_ACTIVATE, POWER_ACTIVATE + ACTIVATE_BLOCK, 1)
    raw = raw.replace(UNSET_OLD, UNSET_NEW, 1)
    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited install.sh on disk.
    _validate(raw, "edited text (not yet written)")
    _write_atomic(installer, raw)
    print("patched: install.sh placement step now places + applies the Intel HWP boost drop-in (patch 81)")

# --- final on-disk validation ---
with open(installer) as f:
    raw = f.read()
_validate(raw, "v2/install.sh on disk")
print("install.sh edit verified (HWP place line + flag + activation present once, guard intact)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. The edited installer must still parse ---
bash -n "$HEXCIRI_REPO_ROOT/v2/install.sh" || die "v2/install.sh fails bash -n after the HWP-boost edit"

printf 'hwp dynamic boost patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 81: Intel HWP dynamic boost staged + placed (PR #20377; silent no-op on AMD/non-HWP)"
