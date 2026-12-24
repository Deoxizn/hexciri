import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-powerprofiles-set"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if new in s:
        print("%s: already present, skipping" % label)
        return
    if old not in s:
        print("%s: anchor not found in %s: %s" % ("ERROR", fp, label), file=sys.stderr)
        sys.exit(1)
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Restore the setter half of upstream #22773 (the original block02.py was
# overwritten by the tray fix), then fold upstream #23902, #24077 and #24316:
# shared state lock, action validation, exact profile matching, saving a
# preference for the inactive source without applying it, and retrying an
# automatic restore through a transient polkit denial.
OLD_HEAD = r'''(( $# <= 2 )) || usage

case "$action" in
  autodetect)
    # Use the same signal as the shell (UPower.onBattery) so every entry point
    # saves and restores the profile under the same ac/battery key.
    if [[ $(busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery 2>/dev/null) == "b true" ]]; then
      action=battery
    else
      action=ac
    fi
    ;;
  ac | battery) ;;
  *) usage ;;
esac

mapfile -t profiles < <(hexciri-powerprofiles-list)

profile_available() {
  [[ " ${profiles[*]} " == *" $1 "* ]]
}

state_dir="${HEXCIRI_POWERPROFILES_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/powerprofiles}"
state_file="$state_dir/$action"
'''

NEW_HEAD = r'''(( $# <= 2 )) || usage
[[ $action == "autodetect" || $action == "ac" || $action == "battery" ]] || usage

state_dir="${HEXCIRI_POWERPROFILES_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/powerprofiles}"
if [[ ${HEXCIRI_POWERPROFILES_LOCKED:-0} != "1" ]]; then
  mkdir -p "$state_dir" || exit
  exec {lock_fd}>"$state_dir/.lock" || exit
  flock "$lock_fd" || exit
fi

# Read UPower.onBattery after waiting for the lock in case the source changed.
active_source=
if [[ $action == "autodetect" || -n $requested_profile ]]; then
  case $(busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery 2>/dev/null) in
    "b true") active_source=battery ;;
    "b false") active_source=ac ;;
  esac
fi

apply_profile=1
if [[ $action == "autodetect" ]]; then
  action=${active_source:-ac}
elif [[ -n $requested_profile && $action != "$active_source" ]]; then
  apply_profile=0
fi
state_file="$state_dir/$action"

mapfile -t profiles < <(hexciri-powerprofiles-list)

profile_available() {
  local available
  for available in "${profiles[@]}"; do
    [[ $available == "$1" ]] && return 0
  done
  return 1
}
'''

OLD_TAIL = r'''powerprofilesctl set "$profile" || exit
hexciri-shell -q battery refreshPowerProfile >/dev/null 2>&1 || true

if [[ -n $requested_profile ]]; then
  mkdir -p "$state_dir"
  printf '%s\n' "$requested_profile" >"$state_file"
fi
'''

NEW_TAIL = r'''if (( apply_profile )); then
  powerprofilesctl set "$profile" || {
    status=$?
    [[ -z $requested_profile ]] || exit "$status"

    # On resume, the charger change can reach us before polkit sees an active session.
    read -ra process </proc/$$/stat
    for attempt in {1..25}; do
      pkcheck --action-id org.freedesktop.UPower.PowerProfiles.switch-profile --process "$$,${process[21]},$UID" &>/dev/null && break
      (( $? == 1 )) || break
      sleep 0.2 || exit
    done
    powerprofilesctl set "$profile" || exit
  }
fi

if [[ -n $requested_profile ]]; then
  printf '%s\n' "$requested_profile" >"$state_file" || exit
fi

if (( apply_profile )); then
  HEXCIRI_POWERPROFILES_LOCKED=0 hexciri-shell -q battery refreshPowerProfile >/dev/null 2>&1 || true
fi
'''

edit(OLD_HEAD, NEW_HEAD, 'powerprofiles-set: lock, exact matches and source-aware apply')
edit(OLD_TAIL, NEW_TAIL, 'powerprofiles-set: retry transient denial, save before refresh')

print("powerprofiles-set lock/apply/retry: %d edits applied" % changed)
