import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-dock"

# hunk 1 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): # omarchy:summary=Configure the app dock
OLD_0 = r"""#!/bin/bash

# omarchy:summary=Configure the dock shown on floating workspaces
# omarchy:group=dock
# omarchy:subcommand=position [top|bottom|left|right] — Set the dock position, or print it when given none
# omarchy:subcommand=autohide [on|off|toggle] — Hide the dock until the pointer reaches its edge, or print the setting
# omarchy:subcommand=pinned [<desktop-id>...] — Set the pinned apps in dock order, or print them
# omarchy:subcommand=pin <desktop-id> — Keep an app in the dock
# omarchy:subcommand=unpin <desktop-id> — Remove an app from the dock
"""

NEW_0 = r"""#!/bin/bash

# omarchy:summary=Configure the app dock
# omarchy:group=dock
# omarchy:subcommand=position [top|bottom|left|right] — Set the dock position, or print it when given none
# omarchy:subcommand=visibility [always|first-app|hidden|off] — Keep the dock out always, until the workspace has a window, or only while the pointer is at its edge, or turn it off; prints the setting when given none
# omarchy:subcommand=background [auto|glassy|none] — Stand the dock's icons on a glassy shelf that blurs what is behind it: once the workspace has a window, always, or never; prints the setting when given none
# omarchy:subcommand=pinned [<desktop-id>...] — Set the pinned apps in dock order, or print them
# omarchy:subcommand=pin <desktop-id> — Keep an app in the dock
# omarchy:subcommand=unpin <desktop-id> — Remove an app from the dock
"""

# hunk 2 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): # omarchy:subcommand=defaults — Restore the default dock settings and pinned apps
OLD_1 = r"""# omarchy:subcommand=pinned [<desktop-id>...] — Set the pinned apps in dock order, or print them
# omarchy:subcommand=pin <desktop-id> — Keep an app in the dock
# omarchy:subcommand=unpin <desktop-id> — Remove an app from the dock
# omarchy:examples=hexciri dock position left | hexciri dock pin folio

set -euo pipefail
"""

NEW_1 = r"""# omarchy:subcommand=pinned [<desktop-id>...] — Set the pinned apps in dock order, or print them
# omarchy:subcommand=pin <desktop-id> — Keep an app in the dock
# omarchy:subcommand=unpin <desktop-id> — Remove an app from the dock
# omarchy:subcommand=defaults — Restore the default dock settings and pinned apps
# omarchy:examples=hexciri dock position left | hexciri dock visibility always | hexciri dock pin folio

set -euo pipefail
"""

# hunk 3 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): position [top|bottom|left|right]     Dock position; prints the current one
OLD_2 = r"""
  position [top|bottom|left|right]     Dock position; prints the current one
                                       when given none
  autohide [on|off|toggle]             Hide the dock until the pointer reaches
                                       its edge; prints on or off when given
                                       none
  pinned [<desktop-id>...]             Pinned desktop ids in dock order; prints
                                       them one per line when given none
  pin <desktop-id>                     Keep an app in the dock
"""

NEW_2 = r"""
  position [top|bottom|left|right]     Dock position; prints the current one
                                       when given none
  visibility [always|first-app|hidden|off]
                                       When the dock is out: always, until the
                                       workspace has a window, only while the
                                       pointer is at its edge, or never; prints
                                       the setting when given none
  background [auto|glassy|none]        Dock background: glassy stands the
                                       icons on a shelf that blurs what is
                                       behind the dock, none leaves them
                                       clear, and auto is clear until the
                                       workspace has a window; prints the
                                       setting when given none
  pinned [<desktop-id>...]             Pinned desktop ids in dock order; prints
                                       them one per line when given none
  pin <desktop-id>                     Keep an app in the dock
"""

# hunk 4 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): them one per line when given none
OLD_3 = r"""                                       them one per line when given none
  pin <desktop-id>                     Keep an app in the dock
  unpin <desktop-id>                   Remove an app from the dock
USAGE
}
"""

NEW_3 = r"""                                       them one per line when given none
  pin <desktop-id>                     Keep an app in the dock
  unpin <desktop-id>                   Remove an app from the dock
  defaults                             Restore the default dock settings and
                                       pinned apps
USAGE
}
"""

# hunk 5 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): echo "Dock position set to $position"
OLD_4 = r"""  echo "Dock position set to $position"
}

current_autohide() {
  jq -r 'if .dock.autohide == true then "on" else "off" end' "$(source_file)"
}

cmd_autohide() {
  if (( $# == 0 )); then
    current_autohide
    return
  fi
"""

NEW_4 = r"""  echo "Dock position set to $position"
}

# Minimized windows wait for the dock to bring them back, so with it turned off
# they return to the workspaces they left.
restore_minimized() {
  local address workspace
  while read -r address workspace; do
    hyprctl dispatch "hl.dsp.window.move({ workspace = \"$workspace\", follow = false, window = \"address:$address\" })" >/dev/null
  done < <(hyprctl clients -j 2>/dev/null | jq -r '.[]
    | select(.workspace.name == "special:minimized")
    | "\(.address) \(first((.tags // [])[] | select(test("^hexciri-minimized-from-[0-9]+$")) | sub("^hexciri-minimized-from-"; "")))"')
}

# A shell.json from before this setting said autohide, which hid the dock
# always; without either, the dock hides once its workspace has a window.
cmd_visibility() {
  if (( $# == 0 )); then
    jq -r '.dock.visibility // (if .dock.autohide == true then "hidden" else "first-app" end)' "$(source_file)"
    return
  fi
"""

# hunk 6 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): return
OLD_5 = r"""    return
  fi

  local value="$1"
  (( $# == 1 )) || fail "autohide takes a single value"
  if [[ $value == "toggle" ]]; then
    if [[ $(current_autohide) == "on" ]]; then
      value=off
    else
      value=on
    fi
  fi
  [[ $value =~ ^(on|off)$ ]] || fail "autohide must be on, off, or toggle"
  commit "$NORMALIZE | .dock.autohide = (\$value == \"on\")" --arg value "$value"
  echo "Dock auto-hide turned $value"
}

cmd_pinned() {
"""

NEW_5 = r"""    return
  fi

  local visibility="$1"
  (( $# == 1 )) || fail "visibility takes a single value"
  [[ $visibility =~ ^(always|first-app|hidden|off)$ ]] || fail "visibility must be always, first-app, hidden, or off"
  commit "$NORMALIZE | .dock.visibility = \$visibility | del(.dock.autohide)" --arg visibility "$visibility"
  [[ $visibility != "off" ]] || restore_minimized
  sync_glass
}

cmd_pinned() {
"""

# hunk 7 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): echo "Unpinned $id from the dock"
OLD_6 = r"""  echo "Unpinned $id from the dock"
}

command="${1:-}"
(( $# > 0 )) && shift
"""

NEW_6 = r"""  echo "Unpinned $id from the dock"
}

# Hyprland blurs behind the dock only while the dock-glassy toggle is on, so it
# follows a dock that is turned on and may show its shelf, reloading Hyprland
# only when it changes. The toggle sits where Hyprland reads it, under XDG_STATE_HOME, as the
# bar's does. A shell.json that can't be read changes nothing.
sync_glass() {
  local dir="${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/toggles/hypr"
  local flag="$dir/dock-glassy.lua"
  local background visibility

  background=$(cmd_background) && visibility=$(cmd_visibility) || return 1
  [[ -n $background && -n $visibility ]] || return 1
  if [[ $background != "none" && $visibility != "off" ]]; then
    [[ ! -f $flag ]] || return 0
    mkdir -p "$dir" && cp "$HEXCIRI_PATH/default/hypr/toggles/dock-glassy.lua" "$flag" || return 1
  else
    [[ -f $flag ]] || return 0
    rm -f "$flag" || return 1
  fi

  # The shell syncs as it starts, which an update does right after replacing
  # Hyprland's binary; that session picks the toggle up when it next reloads.
  HEXCIRI_RELOAD_SKIP_REPLACED=1 hexciri-restart-hyprctl
}

# The dock background is auto, glassy or none, and auto when never
# chosen. A shell.json from before it had one may say backdrop true or false
# instead, which is glassy or none, and setting a background drops it.
cmd_background() {
  if (( $# == 0 )); then
    jq -r '.dock.background // (if .dock.backdrop == false then "none" elif .dock.backdrop == true then "glassy" else "auto" end)' "$(source_file)"
    return
  fi

  local background="$1"
  (( $# == 1 )) || fail "background takes a single value"
  [[ $background =~ ^(auto|glassy|none)$ ]] || fail "background must be auto, glassy, or none"
  commit "$NORMALIZE | .dock.background = \$background | del(.dock.backdrop)" --arg background "$background"
  sync_glass
}

cmd_defaults() {
  (( $# == 0 )) || fail "defaults does not take arguments"
  commit "$NORMALIZE | .dock = \$defaults[0].dock" --slurpfile defaults "$DEFAULTS_FILE"
  sync_glass
}

command="${1:-}"
(( $# > 0 )) && shift
"""

# hunk 8 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): position) cmd_position "$@" ;;
OLD_7 = r"""
case "$command" in
  position) cmd_position "$@" ;;
  autohide) cmd_autohide "$@" ;;
  pinned) cmd_pinned "$@" ;;
  pin) cmd_pin "$@" ;;
  unpin) cmd_unpin "$@" ;;
"""

NEW_7 = r"""
case "$command" in
  position) cmd_position "$@" ;;
  visibility) cmd_visibility "$@" ;;
  background) cmd_background "$@" ;;
  sync-glass) sync_glass || fail "could not change the blur behind the dock" ;;
  pinned) cmd_pinned "$@" ;;
  pin) cmd_pin "$@" ;;
  unpin) cmd_unpin "$@" ;;
"""

# hunk 9 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): pinned) cmd_pinned "$@" ;;
OLD_8 = r"""  pinned) cmd_pinned "$@" ;;
  pin) cmd_pin "$@" ;;
  unpin) cmd_unpin "$@" ;;
  -h | --help | help) usage ;;
  *)
    usage >&2
"""

NEW_8 = r"""  pinned) cmd_pinned "$@" ;;
  pin) cmd_pin "$@" ;;
  unpin) cmd_unpin "$@" ;;
  defaults) cmd_defaults "$@" ;;
  -h | --help | help) usage ;;
  *)
    usage >&2
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = 'cmd_visibility() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'cmd_background() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'cmd_defaults() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-dock visibility/background/defaults/sync-glass")
else:
    print("bin/hexciri-dock already present, skipping")
