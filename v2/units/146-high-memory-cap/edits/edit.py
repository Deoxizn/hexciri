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
