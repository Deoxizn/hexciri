#!/bin/sh
# Leaves the boot splash running into the real root (dracut module
# 50hexciri-splash). Sourced by the init from the pre-pivot hook, so
# early exits use `return`, never `exit`.
#
# As Plymouth does, the splash stays up while the real root boots, its
# progress bar running, rather than leave the screen black until the
# login screen. A unit for this boot only takes it down in the real
# root, just before the login screen, a console login or an emergency
# shell, with the copy of `stop` the real root has: the initramfs's own
# is gone by then.

run=/run/hexciri-splash
newroot=${NEWROOT:-/sysroot}

# Whether crypttab $1 names a volume the real root unlocks at boot with a
# passphrase typed on the console: one without a key file ("-", "none" or no
# third field) and without noauto. No awk in the initramfs: read the fields
# with read instead.
asks_passphrase() {
  local name dev key opts
  while read -r name dev key opts || [ -n "$name" ]; do
    case $name in
      ''|'#'*) continue ;;
    esac
    case ${key:-} in
      ''|-|none) ;;
      *) continue ;;
    esac
    case ",${opts:-}," in
      *,noauto,*) continue ;;
    esac
    return 0
  done < "$1" 2>/dev/null
  return 1
}

# A volume asks_passphrase finds asks on the console while the real root
# boots, which the splash would cover.
session=$(cat "$run/session.pid" 2>/dev/null)
if [ -z "$session" ] || ! kill -0 "$session" 2>/dev/null || asks_passphrase "$newroot/etc/crypttab"; then
    /usr/lib/hexciri-splash/stop
    return 0
fi

# switch_root deletes the initramfs and moves /dev and /sys away, so a splash
# that has not finished starting cannot finish afterwards. Wait for one that
# has already picked a display; one still waiting for a native GPU (or that
# died before coming up) is taken down instead of stalling the boot.
if [ ! -e "$run/ready" ] && [ -e "$run/starting" ]; then
    i=0
    while [ ! -e "$run/ready" ] && kill -0 "$session" 2>/dev/null && [ "$i" -lt 50 ]; do
        sleep 0.1
        i=$((i + 1))
    done
fi
if [ ! -e "$run/ready" ] || ! kill -0 "$session" 2>/dev/null; then
    /usr/lib/hexciri-splash/stop
    return 0
fi

# The real root keeps the /dev/shm the session mounted as its own.
rm -f "$run/shm"

mkdir -p /run/systemd/system
cat >/run/systemd/system/hexciri-splash-stop.service <<'UNIT'
[Unit]
Description=Take down the boot splash
# sysinit.target conflicts with emergency mode; do not pull it in here.
DefaultDependencies=no
After=systemd-user-sessions.service
Before=display-manager.service getty@tty1.service emergency.service rescue.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=-/bin/sh /usr/share/hexciri/default/splash/stop
UNIT
# After switch_root, seatd may not be able to reopen the VT to restore it.
# Reset the emergency console through systemd before it asks for input.
mkdir -p /run/systemd/system/emergency.service.d
cat >/run/systemd/system/emergency.service.d/hexciri-splash.conf <<'UNIT'
[Service]
TTYReset=yes
UNIT
for target in graphical multi-user emergency rescue; do
    mkdir -p "/run/systemd/system/$target.target.wants"
    ln -sf ../hexciri-splash-stop.service "/run/systemd/system/$target.target.wants/"
done
# The splash's displays stay open over the stop for the login screen or the
# desktop to take (default/splash/hold); only a graphical boot has one.
ln -sf /etc/systemd/system/hexciri-splash-hold.service /run/systemd/system/graphical.target.wants/
return 0
