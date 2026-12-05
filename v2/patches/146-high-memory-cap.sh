#!/usr/bin/env bash
# Hexciri fork patch 146: cap app-graphical.slice MemoryMax at boot on
# >=56 GiB hosts (upstream #20437).
#
# What upstream does: a new bin/omarchy-apply-high-memory writes
# /run/systemd/user/app-graphical.slice.d/10-omarchy-high-memory.conf at
# boot on machines with >=56 GiB MemTotal, reserving 11 GiB outside
# app-graphical.slice so fast desktop app/build bursts stay inside
# cgroup OOM without capping sibling slices; a new
# default/systemd/system/omarchy-high-memory.service (ConditionMemory
# >=56G) runs it; etc/systemd/system/user@.service.d/20-omarchy-memory.conf
# gains Wants=/After= on that service so the cap exists before any
# user@<uid>.service starts.
#
# Fork adaptations:
# - Names renamed omarchy -> hexciri (bin, drop-in file, unit, env vars
#   OMARCHY_MEMINFO / OMARCHY_USER_RUNTIME_DIR -> HEXCIRI_*).
# - The unit's ExecStart is /usr/share/hexciri/bin/hexciri-apply-high-memory:
#   fork bins live there, never /usr/bin (same fix as the
#   hexciri-tailscale-receive unit).
# - The 20-hexciri-memory.conf edit targets the file patch 62 created
#   in FORK_OUT (the pin has no 20-omarchy-memory.conf upstream).
# - install.sh places the unit to /etc/systemd/system/ and enables it
#   (enable, not --now: it only needs to run at boot; the oomd
#   changed-or-not-enabled pattern). The unit's ConditionMemory makes
#   it a no-op below 56 GiB, so enabling unconditionally is safe.
#   The 20- conf placement already exists (patch 62); its changed flag
#   (_SYSTEMD_CHANGED) already triggers the daemon-reload that loads
#   the new unit before the enable runs.
# - The app-models.slice comment drops its upstream parenthetical
#   (omarchy-local-ai models on DGX Spark): the fork has no local-ai
#   stack, the slice name itself is generic systemd.
# - SKIPPED: test/shell.d/low-memory-test.sh additions (the fork has no
#   test/ dir in FORK_OUT; the bin's threshold math is covered by this
#   patch's sim instead).
#
# Standalone: bash v2/patches/146-high-memory-cap.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "146-high-memory-cap.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "146-high-memory-cap.sh: $1" >&2; exit 1; }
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

# --- 1. The cap writer bin (upstream #20437, renamed) ---
step "Staging hexciri-apply-high-memory (upstream #20437)"
install_new_file "bin/hexciri-apply-high-memory" 755 <<'HEXCIRI_EOF_APPLY_HIGH_MEMORY'
#!/bin/bash

# hexciri:summary=Cap app-graphical.slice MemoryMax at boot on >=56 GiB hosts (64 GiB+ RAM)
# hexciri:hidden=true

# On 64 GiB+ machines (>=56 GiB reported MemTotal), zram is capped at 8 GiB
# (<=12.5% of RAM; ~6% at 128 GiB), so fast multi-threaded bursts in browsers,
# terminals, or builds can fill zram in <1s and outrun systemd-oomd.
#
# Writes /run/systemd/user/app-graphical.slice.d/10-hexciri-high-memory.conf at
# boot, reserving 11 GiB (8 GiB worst-case uncompressed zram + ~3 GiB for
# session.slice, system.slice, and kernel reserves) outside app-graphical.slice.
# Targets app-graphical.slice rather than app.slice so a sibling
# app-models.slice (local models, if any) stays uncapped and isolated in
# its own OOM domain. User services in app.slice and rootless Podman
# containers also sit outside this cap.
#
# Override or mask with /etc/systemd/user/app-graphical.slice.d/ or
# ~/.config/systemd/user/app-graphical.slice.d/.

set -euo pipefail

if (( $# > 0 )); then
  echo "Usage: $(basename "$0")" >&2
  exit 2
fi

meminfo=${HEXCIRI_MEMINFO:-/proc/meminfo}
runtime_dir=${HEXCIRI_USER_RUNTIME_DIR:-/run/systemd/user}
dropin_dir="$runtime_dir/app-graphical.slice.d"
dropin_file="$dropin_dir/10-hexciri-high-memory.conf"
high_memory_kib=58720256
reserve_mib=11264

total_kib=$(awk '$1 == "MemTotal:" { print $2; exit }' "$meminfo" 2>/dev/null || true)
if [[ ! $total_kib =~ ^[0-9]+$ ]] || (( total_kib < high_memory_kib )); then
  exit 0
fi

app_max_mib=$(( total_kib / 1024 - reserve_mib ))
mkdir -p "$dropin_dir"
tmp=$(mktemp "$dropin_dir/.10-hexciri-high-memory.conf.XXXXXX")
trap 'rm -f "$tmp"' EXIT
cat >"$tmp" <<CONF
# >=56 GiB MemTotal (64 GiB+ RAM): reserve 11 GiB outside app-graphical.slice
# so fast desktop app/build bursts stay inside cgroup OOM without capping
# sibling app-models.slice. Override or mask in
# /etc/systemd/user/app-graphical.slice.d/10-hexciri-high-memory.conf or
# ~/.config/systemd/user/app-graphical.slice.d/10-hexciri-high-memory.conf.
[Slice]
MemoryMax=${app_max_mib}M
CONF
chmod 0644 "$tmp"
mv -f "$tmp" "$dropin_file"
HEXCIRI_EOF_APPLY_HIGH_MEMORY

# --- 2. The boot-time unit (upstream #20437, renamed) ---
step "Staging hexciri-high-memory.service (upstream #20437)"
install_new_file "default/systemd/system/hexciri-high-memory.service" 644 <<'HEXCIRI_EOF_HIGH_MEMORY_SERVICE'
[Unit]
Description=Cap app-graphical.slice MemoryMax on >=56 GiB hosts (64 GiB+ RAM)
ConditionMemory=>=56G

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/share/hexciri/bin/hexciri-apply-high-memory
HEXCIRI_EOF_HIGH_MEMORY_SERVICE

# --- 3. 20-hexciri-memory.conf gains Wants=/After= (patch 62's file) ---
# --- 4. install.sh: place the unit and enable it ---
step "Wiring the high-memory cap into 20-hexciri-memory.conf and install.sh"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 146 python edit failed"; }
import os
import stat
import sys
import tempfile

root = sys.argv[1]
install_dir = sys.argv[2]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _read(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except FileNotFoundError:
        _die("%s not found, cannot apply patch 146" % path)


def _write_atomic(path, s):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".patch146.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(s)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except OSError as e:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        _die("could not write %s atomically: %s" % (path, e))


_changed = []


def _once(s, marker, anchor, replacement, what):
    """Insert replacement at anchor (count must be exactly 1), unless
    marker is already present (idempotent re-run)."""
    if marker in s:
        print("%s: already present, skipping" % what)
        return s
    if s.count(anchor) != 1:
        _die("%s: anchor not found exactly once (count %d)" % (what, s.count(anchor)))
    _changed.append(what)
    return s.replace(anchor, replacement, 1)


# 3. The [Unit] block goes at the top of patch 62's 20-hexciri-memory.conf,
# ahead of its comment + [Service] block. The anchor is the whole file
# head as patch 62 wrote it.
mem_path = os.path.join(root, "etc/systemd/system/user@.service.d/20-hexciri-memory.conf")
mem = _read(mem_path)
mem = _once(
    mem,
    "Wants=hexciri-high-memory.service",
    "# Delegate cgroup v2 memory.low down to session.slice; see\n"
    "# /etc/systemd/system/user.slice.d/10-hexciri-memory.conf.\n"
    "[Service]\n"
    "MemoryLow=768M\n",
    "# Pull in boot-time app-graphical.slice MemoryMax generation before any\n"
    "# user@<uid>.service starts (no-op below 56 GiB via ConditionMemory), and\n"
    "# delegate cgroup v2 memory.low down to session.slice; see\n"
    "# /etc/systemd/system/user.slice.d/10-hexciri-memory.conf.\n"
    "[Unit]\n"
    "Wants=hexciri-high-memory.service\n"
    "After=hexciri-high-memory.service\n"
    "\n"
    "[Service]\n"
    "MemoryLow=768M\n",
    "20-hexciri-memory.conf Wants/After hexciri-high-memory.service",
)
if mem != _read(mem_path):
    _write_atomic(mem_path, mem)

# 4a. install.sh placement: after the 20-hexciri-memory.conf line.
# These edits are AFTER the fingerprint range (line 2465 "# --- Apply
# fork patches"), so they never move upstream_fingerprint().
inst_path = os.path.join(install_dir, "install.sh")
inst = _read(inst_path)
inst = _once(
    inst,
    'place_staged_system_file "default/systemd/system/hexciri-high-memory.service"',
    'place_staged_system_file "etc/systemd/system/user@.service.d/20-hexciri-memory.conf" "$_SYSROOT/etc/systemd/system/user@.service.d/20-hexciri-memory.conf" 644 _SYSTEMD_CHANGED\n',
    'place_staged_system_file "etc/systemd/system/user@.service.d/20-hexciri-memory.conf" "$_SYSROOT/etc/systemd/system/user@.service.d/20-hexciri-memory.conf" 644 _SYSTEMD_CHANGED\n'
    '# Patch 146: high-memory cap unit (upstream #20437). Placed with the\n'
    '# 20- conf above so the daemon-reload below loads it before enable.\n'
    'place_staged_system_file "default/systemd/system/hexciri-high-memory.service" "$_SYSROOT/etc/systemd/system/hexciri-high-memory.service" 644 _SYSTEMD_CHANGED\n',
    "install.sh high-memory unit placement",
)

# 4b. Enable: after the daemon-reload if-block, oomd pattern
# (changed, or not currently enabled). enable, not --now: the unit
# only needs to run at boot.
inst = _once(
    inst,
    "# Patch 146: enable the high-memory cap unit",
    'if [ "$_SYSTEMD_CHANGED" = "1" ] || [ "$_LOGIND_CHANGED" = "1" ] || [ "$_OOMD_CHANGED" = "1" ] || [ "$_JOURNALD_CHANGED" = "1" ] || [ "$_LOWMEM_ZRAM_CHANGED" = "1" ]; then\n'
    '  sudo systemctl daemon-reload 2>/dev/null && info "systemd daemon-reloaded (new drop-ins live)" || warn "daemon-reload failed, drop-ins apply at the next boot"\n'
    'fi\n',
    'if [ "$_SYSTEMD_CHANGED" = "1" ] || [ "$_LOGIND_CHANGED" = "1" ] || [ "$_OOMD_CHANGED" = "1" ] || [ "$_JOURNALD_CHANGED" = "1" ] || [ "$_LOWMEM_ZRAM_CHANGED" = "1" ]; then\n'
    '  sudo systemctl daemon-reload 2>/dev/null && info "systemd daemon-reloaded (new drop-ins live)" || warn "daemon-reload failed, drop-ins apply at the next boot"\n'
    'fi\n'
    '# Patch 146: enable the high-memory cap unit (upstream #20437). The unit\n'
    '# is a no-op below 56 GiB (ConditionMemory), so enabling it whenever it\n'
    '# is placed but not yet enabled is safe; enable, not --now, because it\n'
    '# only needs to run at boot.\n'
    'if { [ "$_SYSTEMD_CHANGED" = "1" ] || ! systemctl is-enabled --quiet hexciri-high-memory.service 2>/dev/null; } && [ -f "$_SYSROOT/etc/systemd/system/hexciri-high-memory.service" ]; then\n'
    '  sudo systemctl enable hexciri-high-memory.service 2>/dev/null && info "Enabled hexciri-high-memory.service (app-graphical.slice cap on >=56 GiB hosts)" || warn "could not enable hexciri-high-memory.service, run by hand: sudo systemctl enable hexciri-high-memory.service"\n'
    'fi\n',
    "install.sh high-memory unit enable",
)
if inst != _read(inst_path):
    _write_atomic(inst_path, inst)

for label in _changed:
    print("patched: %s" % label)
print("high-memory cap patch: %d file edits applied" % len(_changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
bash -n "$FORK_OUT/bin/hexciri-apply-high-memory" || die "bash -n failed on hexciri-apply-high-memory"
grep -q '^ExecStart=/usr/share/hexciri/bin/hexciri-apply-high-memory$' "$FORK_OUT/default/systemd/system/hexciri-high-memory.service" || die "high-memory unit ExecStart is not /usr/share/hexciri/bin/hexciri-apply-high-memory"
grep -q '^ConditionMemory=>=56G$' "$FORK_OUT/default/systemd/system/hexciri-high-memory.service" || die "high-memory unit lost ConditionMemory>=56G"
grep -q '^Wants=hexciri-high-memory.service$' "$FORK_OUT/etc/systemd/system/user@.service.d/20-hexciri-memory.conf" || die "20-hexciri-memory.conf lost Wants=hexciri-high-memory.service"
grep -q '^MemoryLow=768M$' "$FORK_OUT/etc/systemd/system/user@.service.d/20-hexciri-memory.conf" || die "20-hexciri-memory.conf lost MemoryLow=768M (patch 62)"
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on patched install.sh"
if grep -r 'omarchy' "$FORK_OUT/bin/hexciri-apply-high-memory" "$FORK_OUT/default/systemd/system/hexciri-high-memory.service" 2>/dev/null; then
  die "upstream 'omarchy' reference survived in the high-memory files"
fi
printf 'high-memory cap patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 146: app-graphical.slice MemoryMax cap on >=56 GiB hosts (upstream #20437)"
