#!/bin/sh
# Starts the Hexciri boot splash (dracut module 50hexciri-splash), and
# leaves it for the real root to take down.
#
# Runs from dracut's pre-trigger hook: after udev starts, before the
# coldplug trigger, so the splash is up before dracut's crypt hook asks
# for a drive passphrase. Sourced by the init, so early exits use
# `return`, never `exit` (an exit would end the init itself).

# getargbool's default is 0 here: no `splash` on the command line means
# no splash, the opposite of Plymouth's default-on.
getargbool 0 splash || return 0
# Plymouth's switch for the text console turns the splash off too.
case " $(cat /proc/cmdline) " in
  *" plymouth.enable=0 "*) return 0 ;;
esac

run=/run/hexciri-splash
mkdir -m 0700 -p "$run"
# The theme's colors, baked into the image at build time (the module
# reads /var/lib/hexciri/login/colors); the splash reads them from here.
if [ -r /usr/lib/hexciri-splash/colors ]; then
    cp /usr/lib/hexciri-splash/colors "$run/colors"
fi

/usr/lib/hexciri-splash/session </dev/null >"$run/session.log" 2>&1 &
echo $! >"$run/session.pid"
return 0
