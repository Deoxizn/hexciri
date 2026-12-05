#!/usr/bin/env bash
# Hexciri fork patch 143: desktop kernel tuning (upstream #20729 as
# corrected by #20749).
#
# What upstream does: #20729 ships etc/sysctl.d/99-omarchy-desktop.conf
# (split-lock mitigation off, proactive compaction off, vmstat every
# 10s, TCP slow-start-after-idle off, notsent_lowat 128 KiB, socket
# buffer ceilings 16 MiB) plus a khugepaged/defrag=0 line in the THP
# tmpfiles drop-in; #20749 then REMOVES vm.compaction_proactiveness=0
# again, restoring the kernel default (20), because DRM/TTM GPU drivers
# such as Intel Xe rely on proactive compaction to keep high-order
# contiguous blocks available. This patch ports the CORRECTED state:
# the sysctl drop-in below has no compaction_proactiveness line at all.
#
# Devi's caveat, evaluated: the tuning is NOT specific to Omarchy's
# custom linux-omarchy kernel. Every key in the drop-in is a generic
# Linux sysctl, valid on the stock Arch kernel Hexciri runs:
# split_lock_mitigate carries a leading "-" so systemd-sysctl ignores
# it cleanly on CPUs without split-lock detection; vm.stat_interval
# and the net.* keys exist on any modern kernel. The THP tmpfiles
# lines use w!, which systemd-tmpfiles ignores cleanly on kernels
# built without THP (patch 63's file already relies on that). So the
# full corrected tuning ports; only the compaction half is dropped,
# exactly as #20749 dropped it upstream.
#
# Fork adaptations:
# - File renamed 99-omarchy-desktop.conf -> 99-hexciri-desktop.conf.
# - The khugepaged/defrag line appends to etc/tmpfiles.d/hexciri-thp.conf,
#   the file patch 63 created (the pin has no etc/tmpfiles.d/omarchy-thp.conf).
# - install.sh places the sysctl conf and applies it with systemd-sysctl
#   when it changed (the patch 64 NMI-watchdog pattern); the THP apply
#   needs nothing new, patch 63's tmpfiles --create already runs when
#   hexciri-thp.conf changes.
# - SKIPPED: default/settings-runtime-profile doc edit (that file is not
#   copied into FORK_OUT and the PR's anchor context does not exist at
#   the pin; same call patch 63 made) and both migrations/
#   (1795944847.sh, 1795954705.sh: the fork has no migrations/ dir and
#   no migrations runner; install.sh placement + apply is the fork's
#   equivalent of the migration).
#
# Standalone: bash v2/patches/143-kernel-desktop-tuning.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "143-kernel-desktop-tuning.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "143-kernel-desktop-tuning.sh: $1" >&2; exit 1; }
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

# --- 1. Desktop sysctl drop-in, upstream #20729 as corrected by #20749 ---
step "Staging the desktop sysctl tuning (upstream #20729/#20749)"
install_new_file "etc/sysctl.d/99-hexciri-desktop.conf" 644 <<'HEXCIRI_EOF_DESKTOP_SYSCTL'
# Tune kernel VM, split-lock, and client networking defaults for desktop
# responsiveness (upstream #20729 as corrected by #20749).
#
# vm.compaction_proactiveness is deliberately NOT set here: #20749
# restores the kernel default (20), because DRM/TTM GPU drivers such as
# Intel Xe rely on proactive compaction to keep high-order contiguous
# blocks available. Nothing in this file is specific to Omarchy's custom
# kernel: every key is a generic Linux sysctl, valid on the stock Arch
# kernel Hexciri runs.

# Disable x86 split-lock mitigation, which inserts artificial sleep penalties
# on unaligned atomic operations used by games, Wine/Proton, and some JITs.
# Leading "-" lets systemd-sysctl ignore this cleanly on aarch64 and CPUs
# without split-lock detection.
-kernel.split_lock_mitigate = 0

# Collect per-CPU vmstat counters every 10s instead of every 1s on active CPUs
# to reduce periodic vmstat timer work (NOHZ-idle CPUs already quiesce vmstat;
# /proc/meminfo counters such as MemAvailable may lag by up to 10s).
vm.stat_interval = 10

# Keep warm client connections (HTTP/2, SSH, WebSocket) from collapsing back
# into TCP slow-start after brief idle periods.
net.ipv4.tcp_slow_start_after_idle = 0

# Bound unsent bytes queued in the kernel TCP send buffer (128 KiB) to prevent
# local bufferbloat on multiplexed streams while keeping gigabit+ uploads
# saturated.
net.ipv4.tcp_notsent_lowat = 131072

# Raise maximum socket buffer ceilings to 16 MiB for high-bandwidth UDP/QUIC
# protocols (HTTP/3, Tailscale/WireGuard, WebRTC, Moonlight) and raise the TCP
# send autotuning ceiling to match (keeping min/default unchanged; tcp_rmem
# already defaults to a 32 MiB ceiling on Linux 7.x). Pinning tcp_wmem overrides
# kernel RAM-based scaling for per-socket send caps, while net.ipv4.tcp_mem
# still bounds global TCP memory.
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.ipv4.tcp_wmem = 4096 16384 16777216
HEXCIRI_EOF_DESKTOP_SYSCTL

# --- 2. khugepaged/defrag=0 in the THP drop-in (patch 63's file) ---
# --- 3. install.sh: place the sysctl conf and apply it when changed ---
step "Wiring the desktop sysctl into install.sh placement"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 143 python edit failed"; }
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
        _die("%s not found, cannot apply patch 143" % path)


def _write_atomic(path, s):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".patch143.", suffix=".tmp")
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


# 2. khugepaged/defrag line in the THP drop-in patch 63 created. The
# anchor is the madvise w! line (exactly once); the new line goes right
# after it with upstream's comment. No compaction_proactiveness here
# either: #20749 restores the kernel default, and the sysctl drop-in
# above is where that decision lives.
thp_path = os.path.join(root, "etc/tmpfiles.d/hexciri-thp.conf")
thp = _read(thp_path)
thp = _once(
    thp,
    "khugepaged/defrag",
    "w! /sys/kernel/mm/transparent_hugepage/enabled - - - - madvise\n",
    "w! /sys/kernel/mm/transparent_hugepage/enabled - - - - madvise\n"
    "\n"
    "# Keep khugepaged from triggering background compaction when scanning for\n"
    "# MADV_HUGEPAGE collapses, avoiding compaction CPU overhead and zone-lock\n"
    "# contention (at the trade-off of only collapsing when contiguous hugepages are\n"
    "# already free).\n"
    "w! /sys/kernel/mm/transparent_hugepage/khugepaged/defrag - - - - 0\n",
    "THP khugepaged/defrag=0",
)
if thp != _read(thp_path):
    _write_atomic(thp_path, thp)

# 3a. install.sh flag init: own changed-flag next to _SYSCTL_CHANGED.
# This edit is AFTER the fingerprint range (line 2465 "# --- Apply fork
# patches"), so it never moves upstream_fingerprint().
inst_path = os.path.join(install_dir, "install.sh")
inst = _read(inst_path)
inst = _once(
    inst,
    "_DESKTOP_SYSCTL_CHANGED=0",
    "_JOURNALD_CHANGED=0\n_SYSCTL_CHANGED=0\n_THP_CHANGED=0\n",
    "_JOURNALD_CHANGED=0\n_SYSCTL_CHANGED=0\n_DESKTOP_SYSCTL_CHANGED=0\n_THP_CHANGED=0\n",
    "install.sh desktop-sysctl flag init",
)

# 3b. Placement: after the patch 64 NMI watchdog placement line.
inst = _once(
    inst,
    'place_staged_system_file "etc/sysctl.d/99-hexciri-desktop.conf"',
    '# Patch 64: NMI watchdog off.\n'
    'place_staged_system_file "etc/sysctl.d/99-hexciri-nmi-watchdog.conf" "$_SYSROOT/etc/sysctl.d/99-hexciri-nmi-watchdog.conf" 644 _SYSCTL_CHANGED\n',
    '# Patch 64: NMI watchdog off.\n'
    'place_staged_system_file "etc/sysctl.d/99-hexciri-nmi-watchdog.conf" "$_SYSROOT/etc/sysctl.d/99-hexciri-nmi-watchdog.conf" 644 _SYSCTL_CHANGED\n'
    '# Patch 143: desktop VM/split-lock/network sysctl (upstream #20729 as corrected by #20749).\n'
    'place_staged_system_file "etc/sysctl.d/99-hexciri-desktop.conf" "$_SYSROOT/etc/sysctl.d/99-hexciri-desktop.conf" 644 _DESKTOP_SYSCTL_CHANGED\n',
    "install.sh desktop-sysctl placement",
)

# 3c. Apply: after the NMI watchdog apply block (patch 64 pattern:
# apply when the conf changed; at the next boot systemd-sysctl
# applies it anyway).
inst = _once(
    inst,
    "# Patch 143: apply the desktop sysctl tuning",
    'if [ "$_SYSCTL_CHANGED" = "1" ] || { [ -r "$_PROC_SYS/kernel/nmi_watchdog" ] && [ "$(cat "$_PROC_SYS/kernel/nmi_watchdog" 2>/dev/null)" != "0" ]; }; then\n'
    '  if [ -x /usr/lib/systemd/systemd-sysctl ]; then\n'
    '    sudo /usr/lib/systemd/systemd-sysctl "$_SYSROOT/etc/sysctl.d/99-hexciri-nmi-watchdog.conf" 2>/dev/null && info "Applied NMI watchdog off (kernel.nmi_watchdog=0)" || warn "could not apply the NMI watchdog sysctl, it applies at the next boot"\n'
    '  else\n'
    '    warn "/usr/lib/systemd/systemd-sysctl not found, NMI watchdog applies at the next boot"\n'
    '  fi\n'
    'fi\n',
    'if [ "$_SYSCTL_CHANGED" = "1" ] || { [ -r "$_PROC_SYS/kernel/nmi_watchdog" ] && [ "$(cat "$_PROC_SYS/kernel/nmi_watchdog" 2>/dev/null)" != "0" ]; }; then\n'
    '  if [ -x /usr/lib/systemd/systemd-sysctl ]; then\n'
    '    sudo /usr/lib/systemd/systemd-sysctl "$_SYSROOT/etc/sysctl.d/99-hexciri-nmi-watchdog.conf" 2>/dev/null && info "Applied NMI watchdog off (kernel.nmi_watchdog=0)" || warn "could not apply the NMI watchdog sysctl, it applies at the next boot"\n'
    '  else\n'
    '    warn "/usr/lib/systemd/systemd-sysctl not found, NMI watchdog applies at the next boot"\n'
    '  fi\n'
    'fi\n'
    '# Patch 143: apply the desktop sysctl tuning when the conf changed.\n'
    'if [ "$_DESKTOP_SYSCTL_CHANGED" = "1" ] && [ -f "$_SYSROOT/etc/sysctl.d/99-hexciri-desktop.conf" ]; then\n'
    '  if [ -x /usr/lib/systemd/systemd-sysctl ]; then\n'
    '    sudo /usr/lib/systemd/systemd-sysctl "$_SYSROOT/etc/sysctl.d/99-hexciri-desktop.conf" 2>/dev/null && info "Applied desktop sysctl tuning (split-lock off, vm.stat_interval=10, TCP buffers)" || warn "could not apply the desktop sysctl tuning, it applies at the next boot"\n'
    '  else\n'
    '    warn "/usr/lib/systemd/systemd-sysctl not found, desktop sysctl tuning applies at the next boot"\n'
    '  fi\n'
    'fi\n',
    "install.sh desktop-sysctl apply",
)
if inst != _read(inst_path):
    _write_atomic(inst_path, inst)

for label in _changed:
    print("patched: %s" % label)
print("kernel desktop tuning patch: %d file edits applied" % len(_changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q '^-kernel.split_lock_mitigate = 0$' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" || die "desktop sysctl conf lost split_lock_mitigate"
grep -q '^vm.stat_interval = 10$' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" || die "desktop sysctl conf lost vm.stat_interval"
grep -q '^net.ipv4.tcp_wmem = 4096 16384 16777216$' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" || die "desktop sysctl conf lost tcp_wmem"
if grep -q '^vm[./]compaction_proactiveness[[:space:]]*=' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf"; then
  die "desktop sysctl conf sets compaction_proactiveness, #20749 says it stays at the kernel default"
fi
grep -q '^w! /sys/kernel/mm/transparent_hugepage/khugepaged/defrag - - - - 0$' "$FORK_OUT/etc/tmpfiles.d/hexciri-thp.conf" || die "THP conf lost khugepaged/defrag=0"
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on patched install.sh"
if grep -r 'omarchy' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" 2>/dev/null; then
  die "upstream 'omarchy' reference survived in the desktop sysctl conf"
fi
printf 'kernel desktop tuning patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 143: desktop sysctl tuning (upstream #20729 as corrected by #20749; compaction stays at kernel default)"
