import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


SET = "bin/hexciri-powerprofiles-set"

# Upstream #22773: the cycle command and the setter must share one lock, and
# the shell refresh must happen after the preference is written.
edit(SET,
     """(( $# <= 2 )) || usage

case "$action" in
  autodetect)
""",
     """(( $# <= 2 )) || usage
[[ $action == "autodetect" || $action == "ac" || $action == "battery" ]] || usage

state_dir="${HEXCIRI_POWERPROFILES_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/powerprofiles}"
if [[ ${HEXCIRI_POWERPROFILES_LOCKED:-0} != "1" ]]; then
  mkdir -p "$state_dir" || exit
  exec {lock_fd}>"$state_dir/.lock" || exit
  flock "$lock_fd" || exit
fi

# Read UPower.onBattery after waiting for the lock in case the source changed.
case "$action" in
  autodetect)
""",
     "powerprofiles: validate the action and take the lock")

edit(SET,
     """state_dir="${HEXCIRI_POWERPROFILES_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/powerprofiles}"
state_file="$state_dir/$action"

""",
     """state_file="$state_dir/$action"

""",
     "powerprofiles: state dir is already set")

edit(SET,
     """powerprofilesctl set "$profile" || exit
hexciri-shell -q battery refreshPowerProfile >/dev/null 2>&1 || true

if [[ -n $requested_profile ]]; then
  mkdir -p "$state_dir"
  printf '%s\\n' "$requested_profile" >"$state_file"
fi
""",
     """powerprofilesctl set "$profile" || exit

if [[ -n $requested_profile ]]; then
  printf '%s\\n' "$requested_profile" >"$state_file" || exit
fi

HEXCIRI_POWERPROFILES_LOCKED=0 hexciri-shell -q battery refreshPowerProfile >/dev/null 2>&1 || true
""",
     "powerprofiles: save the preference before refreshing the shell")

edit("default/hypr/bindings/media.lua",
     'o.bind("XF86KbdLightOnOff", "Keyboard backlight cycle", "hexciri-brightness-keyboard cycle", { locked = true })\n',
     'o.bind("XF86KbdLightOnOff", "Keyboard backlight cycle", "hexciri-brightness-keyboard cycle", { locked = true })\n'
     'o.bind("XF86PerformanceMode", "Cycle power profile", "hexciri-powerprofiles-cycle", { locked = true })\n',
     "media: XF86PerformanceMode cycles the power profile")

edit("shell/plugins/osd/OsdModel.js",
     '  if (n === "shutdown" || n === "power" || n === "poweroff") return "󰐥"\n',
     '  if (n === "shutdown" || n === "power" || n === "poweroff") return "󰐥"\n'
     '  if (n === "power-profile-power-saver") return "󰌪"\n'
     '  if (n === "power-profile-balanced") return "󰊚"\n'
     '  if (n === "power-profile-performance") return "󰓅"\n',
     "OSD: power profile icons")

print("power profile cycle: %d edits applied" % changed)
