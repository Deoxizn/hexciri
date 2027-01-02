#!/usr/bin/env python3
"""Unit 143 block00: install the plocate prune drop-in and reset old tcp_notsent_lowat."""
import os
import sys
from pathlib import Path

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("kernel desktop tuning: INSTALLER_DIR is required")
path = Path(installer_dir) / "install.sh"
raw = path.read_text(encoding="utf-8")
changed = False

MARKER = "# Patch 26365: prune dev caches and container storage from plocate updatedb."
if MARKER not in raw:
    anchor = 'place_staged_system_file "etc/sysctl.d/99-hexciri-desktop.conf" "$_SYSROOT/etc/sysctl.d/99-hexciri-desktop.conf" 644 _DESKTOP_SYSCTL_CHANGED\n'
    block = anchor + '''# Patch 26365: prune dev caches and container storage from plocate updatedb.
place_staged_system_file "default/systemd/system/plocate-updatedb.service.d/10-hexciri.conf" "$_SYSROOT/usr/lib/systemd/system/plocate-updatedb.service.d/10-hexciri.conf" 644 _SYSTEMD_CHANGED
'''
    if raw.count(anchor) != 1:
        raise SystemExit(f"plocate placement anchor occurs {raw.count(anchor)} times, want 1")
    raw = raw.replace(anchor, block, 1)
    changed = True
    print("patched: install.sh plocate-updatedb drop-in placement")

MIG_MARKER = "# Patch 26295: drop the retired tcp_notsent_lowat limit after the sysctl update."
if MIG_MARKER not in raw:
    anchor = '''# Patch 143: apply the desktop sysctl tuning when the conf changed.
if [ "$_DESKTOP_SYSCTL_CHANGED" = "1" ] && [ -f "$_SYSROOT/etc/sysctl.d/99-hexciri-desktop.conf" ]; then
  if [ -x /usr/lib/systemd/systemd-sysctl ]; then
    sudo /usr/lib/systemd/systemd-sysctl "$_SYSROOT/etc/sysctl.d/99-hexciri-desktop.conf" 2>/dev/null && info "Applied desktop sysctl tuning (split-lock off, vm.stat_interval=10, TCP buffers)" || warn "could not apply the desktop sysctl tuning, it applies at the next boot"
  else
    warn "/usr/lib/systemd/systemd-sysctl not found, desktop sysctl tuning applies at the next boot"
  fi
fi
'''
    block = anchor + '''# Patch 26295: drop the retired tcp_notsent_lowat limit after the sysctl update.
if [ -r /proc/sys/net/ipv4/tcp_notsent_lowat ] && [ "$(cat /proc/sys/net/ipv4/tcp_notsent_lowat 2>/dev/null)" = "131072" ]; then
  if sudo sysctl -q -w net.ipv4.tcp_notsent_lowat=4294967295 2>/dev/null; then
    info "Dropped retired tcp_notsent_lowat limit (restored the kernel default)"
  else
    warn "could not reset tcp_notsent_lowat; the kernel default applies at the next boot"
  fi
fi
'''
    if raw.count(anchor) != 1:
        raise SystemExit(f"tcp_notsent_lowat apply anchor occurs {raw.count(anchor)} times, want 1")
    raw = raw.replace(anchor, block, 1)
    changed = True
    print("patched: install.sh resets the retired tcp_notsent_lowat limit")

if changed:
    path.write_text(raw, encoding="utf-8")
else:
    print("kernel desktop sysctl install edits: already present, skipping")
