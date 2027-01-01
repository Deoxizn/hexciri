"""Wire staged multi-user system files into v2/install.sh (idempotent)."""
import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("multi-user placement: INSTALLER_DIR is required")
path = os.path.join(installer_dir, "install.sh")

ANCHOR = 'place_staged_system_file "etc/pam.d/hexciri-login" "$_SYSROOT/etc/pam.d/hexciri-login" 644\n'
MARKER = "# Unit 233: multi-user login system files (#24764)"
BLOCK = (
    MARKER + "\n"
    'place_staged_system_file "etc/sudoers.d/hexciri-login" "$_SYSROOT/etc/sudoers.d/hexciri-login" 440\n'
    'place_staged_system_file "etc/systemd/system/hexciri-greetd@.service" "$_SYSROOT/etc/systemd/system/hexciri-greetd@.service" 644 _SYSTEMD_CHANGED\n'
    'place_staged_system_file "etc/systemd/system/hexciri-login-select.service" "$_SYSROOT/etc/systemd/system/hexciri-login-select.service" 644 _SYSTEMD_CHANGED\n'
    'place_staged_system_file "etc/systemd/system/sysinit.target.d/10-hexciri-login-select.conf" "$_SYSROOT/etc/systemd/system/sysinit.target.d/10-hexciri-login-select.conf" 644 _SYSTEMD_CHANGED\n'
    'place_staged_system_file "etc/tmpfiles.d/hexciri-people.conf" "$_SYSROOT/etc/tmpfiles.d/hexciri-people.conf" 644\n'
    'place_staged_system_file "etc/systemd/user/pipewire-pulse.service.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/pipewire-pulse.service.d/10-hexciri-no-system-user.conf" 644\n'
    'place_staged_system_file "etc/systemd/user/pipewire-pulse.socket.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/pipewire-pulse.socket.d/10-hexciri-no-system-user.conf" 644\n'
    'place_staged_system_file "etc/systemd/user/pipewire.service.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/pipewire.service.d/10-hexciri-no-system-user.conf" 644\n'
    'place_staged_system_file "etc/systemd/user/pipewire.socket.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/pipewire.socket.d/10-hexciri-no-system-user.conf" 644\n'
    'place_staged_system_file "etc/systemd/user/wireplumber.service.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/wireplumber.service.d/10-hexciri-no-system-user.conf" 644\n'
)

with open(path) as f:
    s = f.read()

if MARKER in s and "10-hexciri-no-system-user.conf" in s:
    print("multi-user placement: already present, skipping")
elif MARKER in s:
    # Upgrade Stage 1 placement block with Stage 2 drop-ins
    tail = 'place_staged_system_file "etc/tmpfiles.d/hexciri-people.conf" "$_SYSROOT/etc/tmpfiles.d/hexciri-people.conf" 644\n'
    extra = (
        'place_staged_system_file "etc/systemd/user/pipewire-pulse.service.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/pipewire-pulse.service.d/10-hexciri-no-system-user.conf" 644\n'
        'place_staged_system_file "etc/systemd/user/pipewire-pulse.socket.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/pipewire-pulse.socket.d/10-hexciri-no-system-user.conf" 644\n'
        'place_staged_system_file "etc/systemd/user/pipewire.service.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/pipewire.service.d/10-hexciri-no-system-user.conf" 644\n'
        'place_staged_system_file "etc/systemd/user/pipewire.socket.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/pipewire.socket.d/10-hexciri-no-system-user.conf" 644\n'
        'place_staged_system_file "etc/systemd/user/wireplumber.service.d/10-hexciri-no-system-user.conf" "$_SYSROOT/etc/systemd/user/wireplumber.service.d/10-hexciri-no-system-user.conf" 644\n'
    )
    if s.count(tail) != 1:
        sys.exit(f"multi-user placement: upgrade anchor occurs {s.count(tail)} times, want 1")
    with open(path, "w") as f:
        f.write(s.replace(tail, tail + extra, 1))
    print("patched: multi-user Stage 2 user drop-in placement in install.sh")
else:
    if s.count(ANCHOR) != 1:
        sys.exit(f"multi-user placement: anchor occurs {s.count(ANCHOR)} times, want 1")
    with open(path, "w") as f:
        f.write(s.replace(ANCHOR, ANCHOR + BLOCK, 1))
    print("patched: multi-user system file placement in install.sh")
print("multi-user placement: done")
