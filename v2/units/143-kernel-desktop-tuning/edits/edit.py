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
