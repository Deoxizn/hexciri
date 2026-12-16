import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("yoga power placement: INSTALLER_DIR is required")
path = os.path.join(installer_dir, "install.sh")

OLD = 'place_staged_system_file "etc/systemd/system/systemd-logind.service.d/10-hexciri-hibernate-swap.conf" "$_SYSROOT/etc/systemd/system/systemd-logind.service.d/10-hexciri-hibernate-swap.conf" 644 _SYSTEMD_CHANGED\n'
NEW = OLD + ('# Yoga Pro 9 N1X (upstream #23418): renegotiate the USB-C contract on AC\n'
             '# so firmware lifts its boot-time power budget. Enabled only on that model.\n'
             'place_staged_system_file "etc/systemd/system/hexciri-yoga-pro9-n1x-power.service" "$_SYSROOT/etc/systemd/system/hexciri-yoga-pro9-n1x-power.service" 644 _SYSTEMD_CHANGED\n')

with open(path) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("yoga power placement: already present, skipping")
else:
    if s.count(OLD) != 1:
        sys.exit("yoga power placement: anchor occurs %d times, want 1" % s.count(OLD))
    with open(path, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: Yoga power service placement in install.sh")
print("yoga power placement: done")
