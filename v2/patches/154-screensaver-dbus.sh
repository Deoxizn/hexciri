#!/usr/bin/env bash
# Hexciri fork patch 154: own org.freedesktop.ScreenSaver in the idle
# service (upstream #20606, 5cf57af).
#
# What upstream does: since the Quickshell idle service replaced hypridle,
# nothing on the session bus owns org.freedesktop.ScreenSaver, so video and
# display wake locks from browsers/players failed with ServiceUnknown and the
# screensaver and lock fired over playing video. Runs a small PyGObject
# helper (screensaver.py) as a child Process of IdleService: owns the name on
# both paths, random nonzero cookies, per-caller ownership, 256 cap, exits 78
# without a bus, restarts after 5s on unexpected crashes. IdleService folds
# active app inhibitors into idleEnabled without writing the stay-awake file,
# stops an active idle-launched screensaver when an inhibitor arrives, flips
# stayAwake directly in idle toggle, and lists appInhibitors in idle status.
#
# Fork evaluation:
# - PORTED whole, renamed: Quickshell.env("OMARCHY_PATH") -> HEXCIRI_PATH in
#   the helper command; screensaver.py itself carries no omarchy strings and
#   lands verbatim (mode 755). The stayAwakeStateProbe command already uses
#   /hexciri/indicators paths in the fork.
# - SKIPPED: tests (no test/ dir in FORK_OUT).
#
# Standalone: bash v2/patches/154-screensaver-dbus.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "154-screensaver-dbus.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "154-screensaver-dbus.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %%s\n' "$rel" >>"$_patch_log"
}
# Replace a whole file from stdin; idempotent via content compare (a missing
# file is created). Used only where upstream rewrote the file end to end.
replace_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ] && cmp -s "$tmp" "$dest"; then
    printf '%%s: already present, skipping\n' "$rel" >>"$_patch_log"
    rm -f "$tmp"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: replaced %%s\n' "$rel" >>"$_patch_log"
}

step "Staging screensaver.py (upstream #20606)"
install_new_file "shell/plugins/services/idle/screensaver.py" 755 <<'HEXCIRI_EOF_SHELL_PLUGINS_SERVICES_IDLE_SCREENSAVER_PY'
#!/usr/bin/python3

# Owns org.freedesktop.ScreenSaver for the idle service, which runs it as a
# child and reads one JSON line per change in the outstanding inhibits.
# Browsers and players request idle inhibition over this D-Bus name
# (xdg-desktop-portal-gtk forwards the Inhibit portal here too), and QML has
# no way to export a D-Bus object of its own.
#
# Only ScreenSaver is owned. Chromium sends audio, downloads, and WebRTC to
# org.freedesktop.PowerManagement, which stays unowned so background music
# cannot pin the screensaver and lock off.

import json
import os
import random
import signal
import sys
import warnings

import gi

warnings.filterwarnings("ignore", message=".*register_object is deprecated.*")

gi.require_version("Gio", "2.0")
gi.require_version("GLibUnix", "2.0")
from gi.repository import Gio, GLib, GLibUnix  # noqa: E402

NAME = "org.freedesktop.ScreenSaver"

# Chromium, Chrome, Electron, Steam, and xdg-desktop-portal-gtk call the
# standard path; Firefox, Zen, and VLC call the legacy KDE path.
PATHS = ["/org/freedesktop/ScreenSaver", "/ScreenSaver"]

MAX_INHIBITORS = 256
MAX_TEXT = 4096
NO_SESSION_BUS_EXIT = 78

INTERFACE = Gio.DBusNodeInfo.new_for_xml("""
<node>
  <interface name="org.freedesktop.ScreenSaver">
    <method name="Inhibit">
      <arg name="application_name" type="s" direction="in"/>
      <arg name="reason_for_inhibit" type="s" direction="in"/>
      <arg name="cookie" type="u" direction="out"/>
    </method>
    <method name="UnInhibit">
      <arg name="cookie" type="u" direction="in"/>
    </method>
  </interface>
</node>
""").interfaces[0]

inhibitors = {}
# Random nonzero start keeps a stale cookie from before a restart from matching
# one handed out since, and avoids 0 (which xdg-desktop-portal-gtk skips on
# UnInhibit).
next_cookie = random.randint(1, 0x7FFFFFFF)
name_owned = False
main_loop = None


def publish():
  payload = {"inhibitors": [{"app": i["app"], "reason": i["reason"]} for i in inhibitors.values()]}
  try:
    print(json.dumps(payload), flush=True)
  except BrokenPipeError:
    devnull = os.open(os.devnull, os.O_WRONLY)
    os.dup2(devnull, sys.stdout.fileno())
    os.close(devnull)
    if main_loop is not None:
      main_loop.quit()
    return False
  return True


def allocate_cookie():
  global next_cookie
  while next_cookie in inhibitors or next_cookie == 0:
    next_cookie = next_cookie % 0xFFFFFFFF + 1
  cookie = next_cookie
  next_cookie = next_cookie % 0xFFFFFFFF + 1
  return cookie


def on_method_call(connection, sender, path, interface, method, params, invocation):
  if method == "Inhibit":
    if len(inhibitors) >= MAX_INHIBITORS:
      invocation.return_dbus_error(
        "org.freedesktop.DBus.Error.LimitsExceeded",
        "too many outstanding inhibits",
      )
      return
    app, reason = params.unpack()
    cookie = allocate_cookie()
    inhibitors[cookie] = {
      "app": str(app)[:MAX_TEXT],
      "reason": str(reason)[:MAX_TEXT],
      "owner": sender,
    }
    if not publish():
      del inhibitors[cookie]
      invocation.return_dbus_error(
        "org.freedesktop.DBus.Error.Failed",
        "idle service disconnected",
      )
      try:
        connection.flush_sync(None)
      except GLib.Error:
        pass
      return
    invocation.return_value(GLib.Variant("(u)", (cookie,)))
  elif method == "UnInhibit":
    (cookie,) = params.unpack()
    invocation.return_value(None)
    # Only the caller that took an inhibit can release it.
    if inhibitors.get(cookie, {}).get("owner") == sender:
      del inhibitors[cookie]
      publish()


# A caller that leaves the bus without UnInhibit, by crashing or quitting
# mid-video, releases everything it held. Only the unique name vanishing means
# it disconnected; dropping a well-known name (like an MPRIS name) leaves it
# connected and inhibiting.
def on_name_owner_changed(connection, sender, path, interface, signal_name, params):
  name, old_owner, new_owner = params.unpack()
  if name != old_owner or new_owner:
    return
  gone = [cookie for cookie, inhibitor in inhibitors.items() if inhibitor["owner"] == old_owner]
  for cookie in gone:
    del inhibitors[cookie]
  if gone:
    publish()


def on_name_acquired(connection, name):
  global name_owned
  name_owned = True


def on_name_lost(connection, name):
  global name_owned
  if name_owned:
    name_owned = False
    if inhibitors:
      inhibitors.clear()
      publish()


# The shell holds this pipe open for as long as it runs, so its closing means
# the shell is gone, however it went.
def on_stdin(fd, condition, loop):
  if condition & GLib.IOCondition.IN and not (condition & (GLib.IOCondition.HUP | GLib.IOCondition.ERR)):
    if os.read(fd, 4096):
      return GLib.SOURCE_CONTINUE
  loop.quit()
  return GLib.SOURCE_REMOVE


def main():
  global main_loop
  try:
    connection = Gio.bus_get_sync(Gio.BusType.SESSION, None)
  except GLib.Error:
    return NO_SESSION_BUS_EXIT

  loop = GLib.MainLoop()
  main_loop = loop

  for path in PATHS:
    connection.register_object(path, INTERFACE, on_method_call)
  connection.signal_subscribe(
    "org.freedesktop.DBus",
    "org.freedesktop.DBus",
    "NameOwnerChanged",
    "/org/freedesktop/DBus",
    None,
    Gio.DBusSignalFlags.NONE,
    on_name_owner_changed,
  )

  # Without DO_NOT_QUEUE a replacement shell restarting before the old helper
  # sees its pipe close queues for the name instead of failing to acquire it.
  Gio.bus_own_name_on_connection(
    connection,
    NAME,
    Gio.BusNameOwnerFlags.NONE,
    on_name_acquired,
    on_name_lost,
  )

  GLibUnix.fd_add_full(
    GLib.PRIORITY_DEFAULT,
    sys.stdin.fileno(),
    GLib.IOCondition.IN | GLib.IOCondition.HUP | GLib.IOCondition.ERR,
    on_stdin,
    loop,
  )
  GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, lambda: (loop.quit(), GLib.SOURCE_REMOVE)[1])
  GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, lambda: (loop.quit(), GLib.SOURCE_REMOVE)[1])

  if not publish():
    return 0
  loop.run()
  return 0


if __name__ == "__main__":
  sys.exit(main())
HEXCIRI_EOF_SHELL_PLUGINS_SERVICES_IDLE_SCREENSAVER_PY

step "Porting upstream edits (screensaver-dbus)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 154 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/plugins/services/idle/Service.qml',
     '  readonly property bool idleEnabled: stayAwakeStateLoaded && !stayAwake', '  readonly property bool idleEnabled: stayAwakeStateLoaded && !stayAwake && !appInhibited',
     'idle Service: app inhibitors gate idleEnabled'),
    ('shell/plugins/services/idle/Service.qml',
     '  property string lastEvent: "starting"\n  property string lastEventAt: ""\n', '  property string lastEvent: "starting"\n  property string lastEventAt: ""\n  // Apps holding org.freedesktop.ScreenSaver inhibits. They suppress idle like\n  // stay-awake without writing the user\'s stay-awake toggle.\n  property var appInhibitors: []\n  readonly property bool appInhibited: appInhibitors.length > 0\n',
     'idle Service: appInhibitors state'),
    ('shell/plugins/services/idle/Service.qml',
     '      stayAwakeStateLoaded: root.stayAwakeStateLoaded,\n      stayAwakeStatePath: root.stayAwakeStatePath,\n', '      stayAwakeStateLoaded: root.stayAwakeStateLoaded,\n      stayAwakeStatePath: root.stayAwakeStatePath,\n      appInhibitors: root.appInhibitors,\n',
     'idle Service: status lists appInhibitors'),
    ('shell/plugins/services/idle/Service.qml',
     '  function setIdleEnabled(value) {\n    return applyStayAwake(!value, true, "ipc")\n  }\n', '  function setIdleEnabled(value) {\n    return applyStayAwake(!value, true, "ipc")\n  }\n\n  function applyAppInhibitors(line) {\n    var inhibitors\n    try {\n      inhibitors = JSON.parse(line).inhibitors\n    } catch (error) {\n      return\n    }\n    if (!Array.isArray(inhibitors)) return\n\n    logEvent("app-inhibitors", inhibitors.map(function(inhibitor) { return inhibitor.app }).join(", ") || "none")\n    root.appInhibitors = inhibitors\n  }\n\n  onAppInhibitedChanged: {\n    if (appInhibited) {\n      if (screensaverProcess.running) screensaverProcess.running = false\n      if (root.screensaverStartedThisCycle) screensaverStopProcess.running = true\n      cancelIdleCycle("app-inhibit")\n    } else {\n      Qt.callLater(root.handleIdleChanged)\n    }\n  }\n',
     'idle Service: applyAppInhibitors + inhibit handling'),
    ('shell/plugins/services/idle/Service.qml',
     '  Process {\n    id: stayAwakeStateProbe', '  Process {\n    id: screensaverInhibitService\n    command: ["/usr/bin/python3", Quickshell.env("HEXCIRI_PATH") + "/shell/plugins/services/idle/screensaver.py"]\n    // The helper exits when this pipe closes, so it cannot outlive the shell.\n    stdinEnabled: true\n    running: true\n    stdout: SplitParser {\n      onRead: function(line) { root.applyAppInhibitors(line) }\n    }\n    onExited: function(exitCode, exitStatus) {\n      root.logEvent("process-exit", "screensaver-inhibit exitCode=" + exitCode + " status=" + exitStatus)\n      root.appInhibitors = []\n      if (exitCode !== 78) screensaverInhibitRestart.restart()\n    }\n  }\n\n  Timer {\n    id: screensaverInhibitRestart\n    interval: 5000\n    repeat: false\n    onTriggered: screensaverInhibitService.running = true\n  }\n\n  Process {\n    id: stayAwakeStateProbe',
     'idle Service: screensaver inhibit helper process + restart timer'),
    ('shell/plugins/services/idle/Service.qml',
     '    function toggle(): string {\n      return root.setIdleEnabled(!root.idleEnabled)\n    }', '    function toggle(): string {\n      return root.setIdleEnabled(root.stayAwake)\n    }',
     'idle Service: toggle flips stayAwake directly'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 154: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q 'screensaverInhibitService' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost the screensaver inhibit service"
grep -q 'applyAppInhibitors' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost applyAppInhibitors"
grep -q 'HEXCIRI_PATH' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost the HEXCIRI_PATH helper command"
python3 -m py_compile "$FORK_OUT/shell/plugins/services/idle/screensaver.py" || die "screensaver.py fails py_compile"
printf 'screensaver dbus patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 154: ScreenSaver D-Bus ownership (helper + idle service; tests skipped)"
