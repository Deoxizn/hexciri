#!/usr/bin/env bash
# Hexciri fork patch 91: tune zram and swappiness for <=8 GiB machines.
# Forward-port of omarchy PR #20420 ("Tune zram and swappiness for 8 GiB
# machines", merged).
#
# What it does (PR behavior, unchanged): on machines with MemTotal <= 9 GiB
# (9,437,184 KiB, which catches 8 GiB machines reading ~7.3-7.9 GiB while
# leaving 12 GiB and larger machines alone) it writes a full-RAM zstd zram
# device plus vm.swappiness=100; on larger machines it removes both confs
# again (the upstream script's else-branch), so a RAM upgrade cannot keep
# full-RAM zram + swappiness 100 behind. Full-RAM zstd (~3:1 on
# desktop/browser pages) with no zram-resident-limit: hitting mem_limit
# returns -ENOMEM on an already-assigned zram slot without overflowing to
# disk swap or tripping oomd's swap limit. swappiness 100 compresses cold
# app.slice pages into zram while session.slice stays pinned in RAM
# (MemorySwapMax=0, patch 62).
#
# Fork adaptations:
# - The fork ships NO zram config and NO swappiness tuning at the pin:
#   copy_subsets never copies default/systemd/zram-generator.conf.d/ or
#   etc/sysctl.d/ into the fork tree, so upstream's default 90-omarchy.conf
#   (half-RAM lzo-rle at the PR base; full-RAM zstd at the pin) is absent
#   here, and these two confs are the fork's only zram/swappiness config.
#   Both files are created whole with their post-PR content.
# - Names follow the installer's rename map (omarchy -> hexciri, applied
#   before patches run): 95-omarchy-low-memory.conf becomes
#   95-hexciri-low-memory.conf, zz-omarchy-low-memory.conf becomes
#   zz-hexciri-low-memory.conf, OMARCHY_* env vars become HEXCIRI_*.
# - The fork does not copy install/hardware/ and never runs upstream's
#   install/hardware/all.sh, so the new install/hardware/low-memory.sh is
#   staged as a fork file (placed to /usr/share/hexciri/install/hardware/
#   by the existing placement copy) and the activation lives in the
#   placement step below, not in an all.sh hook.
# - systemd-zram-generator is NOT installed by EndeavourOS by default
#   (EOS forum: "sudo pacman -Syu zram-generator") and Hexciri installs
#   no package for it, so both the staged script and the placement step
#   gate on the generator being present: without it the zram conf is
#   inert and swappiness=100 would push cold pages to disk swap instead
#   of RAM zram, so nothing is written and a warning names the
#   one-command fix. On a low-RAM machine without it the placement step
#   tries `sudo pacman -S --needed --noconfirm zram-generator` once,
#   best-effort (warns, never aborts the update).
# - Zero overlap with patches 62/63 (verified: neither touches zram or
#   swappiness; 62 only assumes swap exists, this patch supplies the swap
#   device on low-RAM CLUG boxes). 32 GiB-safe by the hard 9,437,184 KiB
#   gate: Devi's machines never take the low-memory branch.
#
# Placement (this patch extends patch 79's explicit placement list --
# 79 globs nothing, every file is a named place_staged_system_file
# line): the two confs are placed only on low-RAM machines with the
# generator present, stale confs are removed otherwise, the sysctl is
# applied live when its conf changed, and dev-zram0.swap restarts only
# while the device is empty (upstream migration's rule: resizing swaps
# the device off first, which faults every stored page back into
# memory). The section marker is patch 79's and is NOT renamed: 79's
# re-run keys its "already present" check on that exact string.
#
# Skipped from the PR: migrations/1795788500.sh (the fork has no
# migrations/ dir and no migrations runner; the placement extension
# below IS the migration equivalent, same shape as patch 72) and
# test/shell.d/low-memory-test.sh (test/ is not in FORK_OUT; the sim
# replays its assertions against the staged script with env overrides,
# see the README section).
#
# Standalone: bash v2/patches/91-zram-swappiness.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file with different content dies rather
#   than clobbering it.
#
# Test hooks (defaults are the live paths): HEXCIRI_SYSROOT prefixes
# every absolute system destination in the placement block (79's
# convention), HEXCIRI_MEMINFO overrides /proc/meminfo, and
# HEXCIRI_ZRAM_GENERATOR overrides /usr/lib/systemd/zram-generator.
# All three are unset in normal use.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "91-zram-swappiness.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "91-zram-swappiness.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins and scripts run via bash).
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

# --- 1. install/hardware/low-memory.sh (new fork file, PR #20420) ---
step "Staging low-memory zram + swappiness script"
install_new_file "install/hardware/low-memory.sh" 644 <<'HEXCIRI_EOF_LOW_MEMORY_SH'
# On <=8 GiB machines, Hexciri ships no zram at all: the fork never copies
# upstream's default zram-generator conf (default/systemd/zram-generator.conf.d/
# is not a copy_subset) and EndeavourOS does not install zram-generator, so
# there is no swap device for patch 62's oomd assumptions to lean on.
#
# Size zram to full RAM with zstd (~3:1 on desktop/browser pages) without a
# zram-resident-limit (hitting mem_limit returns -ENOMEM on an already-assigned
# zram slot without overflowing to disk swap or tripping oomd's swap limit),
# and raise vm.swappiness to 100 so cold app.slice pages compress into zram
# while session.slice stays pinned in RAM (MemorySwapMax=0, patch 62).
meminfo=${HEXCIRI_MEMINFO:-/proc/meminfo}
sysctl_dir=${HEXCIRI_SYSCTL_DIR:-/etc/sysctl.d}
zram_dir=${HEXCIRI_ZRAM_DIR:-/etc/systemd/zram-generator.conf.d}
zram_generator=${HEXCIRI_ZRAM_GENERATOR:-/usr/lib/systemd/zram-generator}
# 9 GiB catches 8 GiB machines (whose MemTotal reads ~7.3-7.9 GiB) while
# leaving 12 GiB and larger machines on the default profile.
low_memory_kib=9437184

write_atomic() {
  local dest=$1 tmp
  tmp=$(mktemp "$(dirname "$dest")/.$(basename "$dest").XXXXXX") || return 1
  if cat >"$tmp" && chmod 0644 "$tmp" && mv -f "$tmp" "$dest"; then
    return 0
  fi
  rm -f "$tmp"
  return 1
}

total_kib=$(awk '$1 == "MemTotal:" { print $2; exit }' "$meminfo" 2>/dev/null)
if [[ ! $total_kib =~ ^[0-9]+$ ]] || (( total_kib == 0 )); then
  return 0 2>/dev/null || exit 0
fi

if (( total_kib <= low_memory_kib )); then
  # Without the generator the zram conf is inert and swappiness=100 would
  # push cold pages to disk swap instead of RAM zram, so write nothing.
  if [[ ! -x $zram_generator && ! -f $zram_generator ]]; then
    echo "Warning: systemd-zram-generator not installed, low-memory zram + swappiness skipped (sudo pacman -S zram-generator)" >&2
    return 0 2>/dev/null || exit 0
  fi

  mkdir -p "$zram_dir" "$sysctl_dir"

  # Named to sort after the default 90-*.conf zram and 99-*-sysctl.conf files.
  write_atomic "$zram_dir/95-hexciri-low-memory.conf" <<'CONF'
# <=8 GiB machines: full-RAM zstd zram; see install/hardware/low-memory.sh.
[zram0]
zram-size = ram
compression-algorithm = zstd
CONF

  write_atomic "$sysctl_dir/zz-hexciri-low-memory.conf" <<'CONF'
# <=8 GiB machines: compress cold app.slice pages to RAM-backed zram instead of
# evicting executable page cache to disk (session.slice has MemorySwapMax=0);
# see install/hardware/low-memory.sh.
vm.swappiness=100
CONF

  # An image's first boot runs this after systemd-sysctl and zram-generator
  # have already run, and its migration is already marked done, so apply now.
  if [[ ${HEXCIRI_IMAGE_DEFERRED_HARDWARE:-} == "1" ]]; then
    sysctl -q -p "$sysctl_dir/zz-hexciri-low-memory.conf" ||
      echo "Warning: could not apply low-memory sysctl override" >&2
    if systemctl daemon-reload; then
      zram_used=$(awk '$1 == "/dev/zram0" { print $4; exit }' /proc/swaps 2>/dev/null)
      if [[ ${zram_used:-0} == "0" ]]; then
        systemctl restart dev-zram0.swap ||
          echo "Warning: could not restart dev-zram0.swap; new zram sizing applies on next boot" >&2
      fi
    else
      echo "Warning: systemctl daemon-reload failed; new zram sizing applies on next boot" >&2
    fi
  fi
else
  rm -f "$zram_dir/95-hexciri-low-memory.conf" "$sysctl_dir/zz-hexciri-low-memory.conf"
fi
HEXCIRI_EOF_LOW_MEMORY_SH

# --- 2. The two etc confs (created whole; the fork ships no zram config) ---
step "Staging low-memory zram + sysctl confs"
install_new_file "etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" 644 <<'HEXCIRI_EOF_ZRAM_CONF'
# <=8 GiB machines: full-RAM zstd zram; see install/hardware/low-memory.sh.
[zram0]
zram-size = ram
compression-algorithm = zstd
HEXCIRI_EOF_ZRAM_CONF
install_new_file "etc/sysctl.d/zz-hexciri-low-memory.conf" 644 <<'HEXCIRI_EOF_SYSCTL_CONF'
# <=8 GiB machines: compress cold app.slice pages to RAM-backed zram instead of
# evicting executable page cache to disk (session.slice has MemorySwapMax=0);
# see install/hardware/low-memory.sh.
vm.swappiness=100
HEXCIRI_EOF_SYSCTL_CONF

# --- 3. Validate: staged confs must byte-match the script's heredocs ---
step "Validating staged confs against low-memory.sh"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 91 staged-confs validation failed"; }
import re
import sys

fork = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


with open(fork + "/install/hardware/low-memory.sh", encoding="utf-8") as f:
    script = f.read()

for conf_name, staged_rel in (
    ("95-hexciri-low-memory.conf", "etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf"),
    ("zz-hexciri-low-memory.conf", "etc/sysctl.d/zz-hexciri-low-memory.conf"),
):
    m = re.search(
        r'write_atomic "\$[a-z_]+dir/%s" <<\'CONF\'\n(.*?)\nCONF' % re.escape(conf_name),
        script,
        re.DOTALL,
    )
    if not m:
        _die("low-memory.sh has no heredoc for %s" % conf_name)
    with open(fork + "/" + staged_rel, encoding="utf-8") as f:
        staged = f.read()
    if m.group(1) + "\n" != staged:
        _die("staged %s differs from the low-memory.sh heredoc for it" % staged_rel)

if "omarchy" in script:
    _die("upstream 'omarchy' reference survived in staged low-memory.sh")
for rel in (
    "etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf",
    "etc/sysctl.d/zz-hexciri-low-memory.conf",
):
    with open(fork + "/" + rel, encoding="utf-8") as f:
        if "omarchy" in f.read():
            _die("upstream 'omarchy' reference survived in staged %s" % rel)
print("staged confs match the low-memory.sh heredocs, no omarchy references")
PY
cat "$_PY_OUT" >>"$_patch_log"
rm -f "$_PY_OUT"
bash -n "$FORK_OUT/install/hardware/low-memory.sh" || die "bash -n failed on staged low-memory.sh"
grep -q '^zram-size = ram$' "$FORK_OUT/etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" || die "staged zram conf lost zram-size = ram"
grep -q '^compression-algorithm = zstd$' "$FORK_OUT/etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" || die "staged zram conf lost compression-algorithm = zstd"
grep -q '^vm.swappiness=100$' "$FORK_OUT/etc/sysctl.d/zz-hexciri-low-memory.conf" || die "staged sysctl conf lost vm.swappiness=100"

# --- 4. Extend patch 79's placement section in v2/install.sh ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern). Patch 79's section is added to the running
# installer at update time, so this edit lands on the post-79/80 text,
# never on the repo's bare install.sh: the anchors below die loudly
# when the section is absent. The flag-init and unset anchors are by
# SHAPE, not exact text (revised 2026-11-28, same treatment as revised
# patch 86): patch 81 inserts _HWP_CHANGED into both the flag-init
# block and the unset line, so the exact pre-81 texts no longer occur
# once 81 has run in the same apply.sh invocation.
step "Adding low-memory placement to the install.sh placement step"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 91 install.sh edit failed"; }
import sys

repo = sys.argv[1]
installer = repo + "/v2/install.sh"

MARKER = "# Patch 91: low-memory zram + swappiness (PR #20420)."
PLACE_ANCHOR = 'place_staged_system_file "etc/tmpfiles.d/hexciri-power-profiles.conf" "$_SYSROOT/etc/tmpfiles.d/hexciri-power-profiles.conf" 644 _POWER_CHANGED'
# Flag-init anchor: the "_USER_CHANGED=0" line, by shape. Patch 81 inserts
# "_HWP_CHANGED=0" between "_POWER_CHANGED=0" and "_USER_CHANGED=0", so the
# exact pre-81 two-line text no longer occurs after 81 runs; the single
# _USER_CHANGED=0 line (the last flag init) survives it, and this patch
# appends its two flag inits after that line, as the original did.
USER_FLAG = "_USER_CHANGED=0\n"


def _unset_lines(text):
    # The placement section's final unset line, by shape: the one line
    # starting with "unset _SYSROOT" whose flag list ends with
    # _OOMD_RESTART. Its exact text changes as patches extend the
    # placement step (81 inserts _HWP_CHANGED, this patch appends the
    # _LOWMEM_* flags), so only the shape is stable (revised 2026-11-28,
    # same treatment as revised patch 86).
    return [ln for ln in text.splitlines()
            if ln.startswith("unset _SYSROOT") and "_OOMD_RESTART" in ln]
RELOAD_ANCHOR = 'if [ "$_SYSTEMD_CHANGED" = "1" ] || [ "$_LOGIND_CHANGED" = "1" ] || [ "$_OOMD_CHANGED" = "1" ] || [ "$_JOURNALD_CHANGED" = "1" ]; then'
THP_ANCHOR = "# THP madvise + power-profiles seed: tmpfiles --create is idempotent"

PLACE_BLOCK = r'''
# Patch 91: low-memory zram + swappiness (PR #20420).
# Gate: MemTotal <= 9437184 KiB (9 GiB) AND systemd-zram-generator
# installed. Without the generator the zram conf is inert and
# swappiness=100 would push cold pages to disk swap instead of RAM
# zram, so both confs stay unplaced and a warning names the fix; on a
# low-RAM machine without it, try installing the generator once,
# best-effort. Above the gate, stale confs are removed (the staged
# script's else-branch): a RAM upgrade must not keep full-RAM zram +
# swappiness 100. An unreadable MemTotal skips the whole block, like
# the staged script. HEXCIRI_MEMINFO / HEXCIRI_ZRAM_GENERATOR are
# sim-only overrides for the live paths (79's HEXCIRI_SYSROOT pattern).
_LOWMEM_MEMINFO="${HEXCIRI_MEMINFO:-/proc/meminfo}"
_LOWMEM_GENERATOR="${HEXCIRI_ZRAM_GENERATOR:-/usr/lib/systemd/zram-generator}"
_LOWMEM_TOTAL_KIB="$(awk '$1 == "MemTotal:" { print $2; exit }' "$_LOWMEM_MEMINFO" 2>/dev/null || true)"
if [[ ! $_LOWMEM_TOTAL_KIB =~ ^[0-9]+$ ]] || (( _LOWMEM_TOTAL_KIB == 0 )); then
  warn "low-memory check skipped, could not read MemTotal from $_LOWMEM_MEMINFO"
elif (( _LOWMEM_TOTAL_KIB <= 9437184 )); then
  if [ ! -x "$_LOWMEM_GENERATOR" ] && [ ! -f "$_LOWMEM_GENERATOR" ]; then
    if sudo pacman -S --needed --noconfirm zram-generator 2>/dev/null; then
      info "Installed zram-generator (low-memory zram now available)"
    else
      warn "systemd-zram-generator not installed, low-memory zram + swappiness skipped (install by hand: sudo pacman -S zram-generator)"
    fi
  fi
  if [ -x "$_LOWMEM_GENERATOR" ] || [ -f "$_LOWMEM_GENERATOR" ]; then
    place_staged_system_file "etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" "$_SYSROOT/etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" 644 _LOWMEM_ZRAM_CHANGED
    place_staged_system_file "etc/sysctl.d/zz-hexciri-low-memory.conf" "$_SYSROOT/etc/sysctl.d/zz-hexciri-low-memory.conf" 644 _LOWMEM_SYSCTL_CHANGED
  fi
else
  for _lowmem_stale in "$_SYSROOT/etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" "$_SYSROOT/etc/sysctl.d/zz-hexciri-low-memory.conf"; do
    if [ -e "$_lowmem_stale" ]; then
      if sudo rm -f "$_lowmem_stale" 2>/dev/null; then
        info "Removed stale low-memory conf: $_lowmem_stale"
        _LOWMEM_ZRAM_CHANGED=1
        _LOWMEM_SYSCTL_CHANGED=1
      else
        warn "could not remove stale low-memory conf $_lowmem_stale"
      fi
    fi
  done
  unset _lowmem_stale
fi
unset _LOWMEM_MEMINFO _LOWMEM_GENERATOR _LOWMEM_TOTAL_KIB
'''

ACTIVATE_BLOCK = r'''# Patch 91: apply low-memory swappiness + zram sizing when the confs
# changed. The daemon-reload above already ran when _LOWMEM_ZRAM_CHANGED
# is set (it is part of that condition). swappiness applies now via
# systemd-sysctl; the zram device restarts only while it is empty,
# otherwise the new sizing applies on the next boot (upstream
# migration's rule). On conf removal there is no restart: the old zram
# device keeps its sizing until reboot, and the live swappiness keeps
# its value until reboot too (upstream does not reset it either).
if [ "$_LOWMEM_SYSCTL_CHANGED" = "1" ] && [ -f "$_SYSROOT/etc/sysctl.d/zz-hexciri-low-memory.conf" ]; then
  if [ -x /usr/lib/systemd/systemd-sysctl ]; then
    sudo /usr/lib/systemd/systemd-sysctl "$_SYSROOT/etc/sysctl.d/zz-hexciri-low-memory.conf" 2>/dev/null && info "Applied low-memory swappiness=100" || warn "could not apply the low-memory swappiness, it applies at the next boot"
  else
    sudo sysctl -q -p "$_SYSROOT/etc/sysctl.d/zz-hexciri-low-memory.conf" 2>/dev/null && info "Applied low-memory swappiness=100" || warn "could not apply the low-memory swappiness, it applies at the next boot"
  fi
fi
if [ "$_LOWMEM_ZRAM_CHANGED" = "1" ] && [ -f "$_SYSROOT/etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf" ]; then
  _LOWMEM_ZRAM_USED="$(awk '$1 == "/dev/zram0" { print $4; exit }' "${HEXCIRI_SWAPS:-/proc/swaps}" 2>/dev/null || true)"
  if [ "${_LOWMEM_ZRAM_USED:-0}" = "0" ]; then
    sudo systemctl restart dev-zram0.swap 2>/dev/null && info "Restarted dev-zram0.swap (full-RAM zstd zram now live)" || warn "could not restart dev-zram0.swap, new zram sizing applies on next boot"
  else
    warn "zram0 is in use, new zram sizing applies on next boot"
  fi
  unset _LOWMEM_ZRAM_USED
fi
'''

PLACEMENT_MARKER = "# --- Place staged system configs (patches 38, 39, 48, 55, 62, 63, 64, 65) ---"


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
        _die('patch 91 marker occurs %d times in %s, want exactly 1' % (text.count(MARKER), where))
    if text.count(PLACEMENT_MARKER) != 1:
        _die('patch 79 placement-step marker occurs %d times in %s, want exactly 1' % (text.count(PLACEMENT_MARKER), where))
    for needle, want in (
        ('place_staged_system_file "etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf"', 1),
        ('place_staged_system_file "etc/sysctl.d/zz-hexciri-low-memory.conf"', 1),
        ('_LOWMEM_ZRAM_CHANGED=0', 1),
        ('_LOWMEM_SYSCTL_CHANGED=0', 1),
        ('|| [ "$_LOWMEM_ZRAM_CHANGED" = "1" ]', 1),
        ('Applied low-memory swappiness=100', 2),
        ('Restarted dev-zram0.swap (full-RAM zstd zram now live)', 1),
        ('sudo pacman -S --needed --noconfirm zram-generator', 1),
    ):
        if text.count(needle) != want:
            _die('patched install.sh lacks exactly %d of %r in %s (got %d)' % (want, needle, where, text.count(needle)))
    if '_LOWMEM_ZRAM_CHANGED _LOWMEM_SYSCTL_CHANGED' not in text:
        _die('patched install.sh does not unset the low-memory flags (%s)' % where)


try:
    with open(installer) as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in repo, cannot add the low-memory placement" % installer)

if MARKER in raw:
    print("install.sh low-memory placement already present, skipping")
else:
    for anchor, label in (
        (PLACE_ANCHOR, "patch 65 place line"),
        (USER_FLAG, "placement flag init (_USER_CHANGED=0)"),
        (RELOAD_ANCHOR, "placement daemon-reload condition"),
        (THP_ANCHOR, "THP comment"),
    ):
        if raw.count(anchor) != 1:
            _die('%s occurs %d times, want exactly 1 (patch 79 placement step not applied?)' % (label, raw.count(anchor)))
    _unset = _unset_lines(raw)
    if len(_unset) != 1:
        _die('placement flag unset occurs %d times, want exactly 1 (patch 79 placement step not applied?)' % len(_unset))
    raw = raw.replace(PLACE_ANCHOR, PLACE_ANCHOR + PLACE_BLOCK, 1)
    raw = raw.replace(USER_FLAG, USER_FLAG + "_LOWMEM_ZRAM_CHANGED=0\n_LOWMEM_SYSCTL_CHANGED=0\n", 1)
    raw = raw.replace(_unset[0], _unset[0] + " _LOWMEM_ZRAM_CHANGED _LOWMEM_SYSCTL_CHANGED", 1)
    raw = raw.replace(RELOAD_ANCHOR, RELOAD_ANCHOR[:-len("; then")] + ' || [ "$_LOWMEM_ZRAM_CHANGED" = "1" ]; then', 1)
    raw = raw.replace(THP_ANCHOR, ACTIVATE_BLOCK + THP_ANCHOR, 1)
    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited install.sh on disk.
    _validate(raw, "edited text (not yet written)")
    _write_atomic(installer, raw)
    print("patched: install.sh placement step now places low-memory zram + swappiness (patch 91)")

# --- final on-disk validation: the block must be present exactly once, the 79 section intact ---
with open(installer) as f:
    raw = f.read()
_validate(raw, "v2/install.sh on disk")
print("install.sh edit verified (low-memory placement present once, 79 section intact)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 5. The edited installer must still parse ---
bash -n "$HEXCIRI_REPO_ROOT/v2/install.sh" || die "v2/install.sh fails bash -n after the low-memory placement edit"

printf 'zram/swappiness patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 91: low-memory zram + swappiness=100 (PR #20420; staged confs + script, placement step extended)"
