#!/bin/sh
# Takes the boot splash down from an emergency shell (dracut module
# 50hexciri-splash). Sourced by the init, so no `exit` here.
/usr/lib/hexciri-splash/stop
