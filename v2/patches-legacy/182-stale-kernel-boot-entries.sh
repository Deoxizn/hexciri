#!/usr/bin/env bash
# Hexciri fork patch 182: prune stale kernel boot entries on update.
#
# The report (2026-12-06, Devi, dokoz): after the kernel updated from
# 7.3.6 to 7.3.7, the stale 7.3.6 boot entries in /efi/loader/entries/
# kept coming back and caused a failed boot (emergency mode: the 7.3.6
# package is gone, so the old kernel has no modules). Devi deleted the
# .conf files by hand, but the next hexciri update brought them back.
#
# Root cause: deleting the .conf files can never stick while the
# orphaned modules dir remains. `reinstall-kernels` (systemd) regenerates
# boot entries for every kernel version present in /usr/lib/modules/.
# The old modules dir /usr/lib/modules/7.3.6-arch1-2 still exists on the
# machine even though the linux 7.3.6 package is gone (dkms-built files
# and/or an interrupted transaction left it behind), so every
# reinstall-kernels recreates the 7.3.6 entries from it. Patch 181's
# boot splash provision step runs `sudo reinstall-kernels` when
# /etc/kernel/cmdline changed, which is what brought the entries back
# after Devi deleted them.
#
# What it does:
#   1. A helper bin, hexciri-boot-prune-stale-kernels (staged to
#      FORK_OUT/bin/, placed to /usr/share/hexciri/bin/): removes boot
#      entries AND orphaned module dirs for kernel versions whose
#      package is gone, so reinstall-kernels can never regenerate them.
#      Guards, never touched:
#        * the running kernel (uname -r)
#        * any version whose vmlinuz is owned by an installed package
#          (pacman -Qo); covers linux, linux-lts, linux-zen, etc.
#        * entries whose filename does not parse as a kernel-install
#          entry (<32-hex machine-id>-<version>[-fallback].conf)
#      It also deletes .conf entries whose version has no modules dir
#      at all (entries that outlived their kernel). Best-effort: it
#      prints what it pruned and exits 0 even when there is nothing
#      to do or the boot layout is unfamiliar, so it never fails the
#      update. It runs as root (the installer calls it with sudo).
#   2. A provision step in install.sh, before the SDDM fingerprint
#      section, that runs the helper on every update. Ordering note:
#      the boot splash step (patch 181) runs reinstall-kernels earlier
#      in the same update, so on the first update that lands this
#      patch the stale entries are regenerated and then pruned in the
#      same run; the orphaned modules dirs are gone by the end of the
#      run, so later updates never regenerate them. The final on-disk
#      state is what matters, and it has no stale entries.
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. The fold (same edit in the committed
# install.sh) is what makes it persist: patch 126's git_sync restore
# reverts install.sh to the committed version on every update, and
# patch 127's skip state means this patch does not re-run, so without
# the fold the fix would last exactly one update.
#
# Standalone: bash v2/patches/182-stale-kernel-boot-entries.sh [FORK_OUT]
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
# Sim: stale-kernel-entries/sim/sim182.py replays this patch onto the
# real install.sh and checks: bash -n clean, idempotent second run,
# the step lands exactly once and nothing else changes, a drifted tree
# dies nonzero; and a behaviour harness with a fake root (fake
# /usr/lib/modules/, fake entries dir, stubbed pacman/kernel-install/
# uname) proves the helper removes the stale 7.3.6 entries + modules
# dir, leaves the running/owned 7.3.7 kernel alone, prunes .conf
# entries with no modules dir, and is a no-op on a second run.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "182-stale-kernel-boot-entries.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }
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

# --- 1. Stage the prune helper bin ---
step "Pruning stale kernel boot entries (patch 182)"
install_new_file "bin/hexciri-boot-prune-stale-kernels" 755 <<'HEXCIRI_EOF_182_BIN_PRUNE'
#!/usr/bin/env bash
# hexciri-boot-prune-stale-kernels: remove boot entries (and orphaned
# module dirs) for kernels whose package is gone.
#
# A kernel whose package is gone must not leave a boot entry behind:
# its orphaned /usr/lib/modules/<ver>/ makes `reinstall-kernels`
# regenerate the entry on every update (7.3.6 came back after Devi
# deleted it by hand, because the boot splash step runs
# reinstall-kernels). Deleting the .conf files alone can never stick
# while the orphaned modules dir remains, so this removes both.
#
# Guards, never touched:
#   * the running kernel (uname -r)
#   * any version whose vmlinuz is owned by an installed package
#     (pacman -Qo); covers linux, linux-lts, linux-zen, etc.
#   * entries whose filename does not parse as a kernel-install entry
#     (<32-hex machine-id>-<version>[-fallback].conf)
# It also deletes .conf entries whose version has no modules dir at all
# (entries that outlived their kernel). Best-effort: prints what it
# pruned and exits 0 even when there is nothing to do or the boot layout
# is unfamiliar. Run as root (the installer calls it with sudo).
#
# Test overrides (sim only, never set on a real machine):
#   HEXCIRI_MODULES_DIR  - modules root (default /usr/lib/modules)
#   HEXCIRI_ENTRIES_DIRS - space-separated entries dirs (default:
#                          /efi/loader/entries and /boot/loader/entries,
#                          whichever exist)
set -u

RUNNING="$(uname -r 2>/dev/null || true)"
MODULES_DIR="${HEXCIRI_MODULES_DIR:-/usr/lib/modules}"
if [ -n "${HEXCIRI_ENTRIES_DIRS:-}" ]; then
  ENTRIES_DIRS="$HEXCIRI_ENTRIES_DIRS"
else
  ENTRIES_DIRS=""
  for _d in /efi/loader/entries /boot/loader/entries; do
    [ -d "$_d" ] && ENTRIES_DIRS="$ENTRIES_DIRS $_d"
  done
fi
HAVE_PACMAN=0
command -v pacman >/dev/null 2>&1 && HAVE_PACMAN=1

# is_live <version>: 0 if the running kernel or owned by an installed
# package (pacman owns its vmlinuz). Without pacman, only the running
# kernel counts as live (fail safe: never guess ownership).
is_live() {
  local ver="$1"
  [ -n "$ver" ] || return 1
  [ "$ver" = "$RUNNING" ] && return 0
  if [ "$HAVE_PACMAN" = "1" ]; then
    pacman -Qo --quiet "$MODULES_DIR/$ver/vmlinuz" >/dev/null 2>&1 && return 0
  fi
  return 1
}

# version_from_entry <filename>: print the kernel version from a
# kernel-install loader entry name, or fail when it does not parse.
# The -fallback suffix is stripped first, so a greedy match cannot
# swallow it into the version.
version_from_entry() {
  local base="${1##*/}" rest
  case "$base" in
    *-fallback.conf) rest="${base%-fallback.conf}" ;;
    *.conf) rest="${base%.conf}" ;;
    *) return 1 ;;
  esac
  if [[ "$rest" =~ ^[0-9a-f]{32}-([0-9][0-9a-z._-]*)$ ]]; then
    printf '%s' "${BASH_REMATCH[1]}"
    return 0
  fi
  return 1
}

# A modules-dir name is a kernel version only when it starts with a
# digit (and has no slash; it comes from a basename, so it cannot).
is_version_dir() {
  case "$1" in
    [0-9]*) return 0 ;;
    *) return 1 ;;
  esac
}

PRUNED=0

# 1. Orphaned modules dirs: remove their entries, then the dir itself,
#    so reinstall-kernels can never regenerate them. Only when pacman
#    is available to prove non-ownership; without it, skip the dir
#    removal entirely (fail safe).
if [ "$HAVE_PACMAN" = "1" ] && [ -d "$MODULES_DIR" ]; then
  for _md in "$MODULES_DIR"/*/; do
    [ -d "$_md" ] || continue
    _ver="${_md%/}"
    _ver="${_ver##*/}"
    is_version_dir "$_ver" || continue
    if is_live "$_ver"; then continue; fi
    if command -v kernel-install >/dev/null 2>&1; then
      kernel-install remove "$_ver" >/dev/null 2>&1 || true
    fi
    for _ed in $ENTRIES_DIRS; do
      rm -f "$_ed"/*-"$_ver".conf "$_ed"/*-"$_ver"-fallback.conf 2>/dev/null || true
    done
    rm -rf -- "$MODULES_DIR/$_ver" 2>/dev/null || true
    printf 'hexciri-boot-prune-stale-kernels: pruned orphaned kernel %s (entries + modules dir)\n' "$_ver"
    PRUNED=1
  done
fi

# 2. Orphaned entries: a .conf whose version has no modules dir and is
#    not live can never boot; delete it. This also covers the case where
#    the modules dir is already gone but the entry persisted.
for _ed in $ENTRIES_DIRS; do
  [ -d "$_ed" ] || continue
  for _conf in "$_ed"/*.conf; do
    [ -f "$_conf" ] || continue
    _ver="$(version_from_entry "$_conf")" || continue
    [ -n "$_ver" ] || continue
    [ -d "$MODULES_DIR/$_ver" ] && continue
    if is_live "$_ver"; then continue; fi
    rm -f -- "$_conf" 2>/dev/null || true
    printf 'hexciri-boot-prune-stale-kernels: pruned stale boot entry %s\n' "$_conf"
    PRUNED=1
  done
done

[ "$PRUNED" = "1" ] || printf 'hexciri-boot-prune-stale-kernels: no stale kernel entries\n'
exit 0
HEXCIRI_EOF_182_BIN_PRUNE

# --- 2. install.sh: prune step before the SDDM fingerprint section ---
step "Wiring the stale-kernel prune into install.sh (patch 182)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 182 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot prune stale kernel boot entries" % rel)


def edit(label, old, new, marker):
    global s
    # Skip when the marker (unique to the applied step) is already
    # present. The anchor text itself is preserved by the edit (the
    # SDDM fingerprint header still follows the step), so `old` being
    # present does NOT mean the step is missing; only the marker
    # proves the step landed.
    if marker in s:
        print("%s: already present, skipping" % label)
        return False
    if s.count(old) != 1:
        _die("%s anchor not found exactly once in %s (count %d)" % (label, rel, s.count(old)))
    s = s.replace(old, new, 1)
    print("patched: %s" % label)
    return True


changed = []

# The prune step goes immediately before the SDDM fingerprint section.
# That is after the boot splash step (patch 181) in the local install.sh,
# so on the first update that lands this patch the stale entries are
# regenerated and then pruned in the same run; the orphaned modules dirs
# are gone by the end of the run, so later updates never regenerate them.
OLD_FP = """# --- SDDM fingerprint (login unlock, 2026-11-23) ---
# hexciri_has_fingerprint_reader / hexciri_finger_enrolled (2026-11-24,
"""

NEW_FP = """# Patch 182: prune stale kernel boot entries (2026-12-06). A kernel whose
# package is gone must not leave a boot entry behind: its orphaned
# /usr/lib/modules/<ver>/ makes reinstall-kernels regenerate the entry on
# every update (7.3.6 came back after Devi deleted it by hand, because
# patch 181's boot splash step runs reinstall-kernels). Prune before any
# reinstall-kernels in this update, so the entries it writes are only for
# live kernels. Best-effort: never fails the install.
step "Pruning stale kernel boot entries"
if [ -x "$HEXCIRI_PATH/bin/hexciri-boot-prune-stale-kernels" ]; then
  sudo "$HEXCIRI_PATH/bin/hexciri-boot-prune-stale-kernels" 2>/dev/null || warn "stale kernel prune failed, stale boot entries may remain (run by hand: sudo hexciri-boot-prune-stale-kernels)"
fi

# --- SDDM fingerprint (login unlock, 2026-11-23) ---
# hexciri_has_fingerprint_reader / hexciri_finger_enrolled (2026-11-24,
"""

changed.append(edit("install.sh prune stale kernel boot entries step",
                    OLD_FP, NEW_FP,
                    "Patch 182: prune stale kernel boot entries"))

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
print("stale kernel prune patch: %d file edits applied" % sum(1 for c in changed if c))
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 182 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

# Syntax-check the edited installer and the staged helper.
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on patched install.sh"
bash -n "$FORK_OUT/bin/hexciri-boot-prune-stale-kernels" || die "bash -n failed on staged hexciri-boot-prune-stale-kernels"

info "  stale kernel prune: orphaned kernels pruned on update, reinstall-kernels can no longer resurrect them (patch 182)"

[ "$CHANGED" = "1" ] || info "  stale kernel prune: already present, skipping"
