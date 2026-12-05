#!/usr/bin/env bash
# Hexciri fork patch 167: hidden browser prewarm (upstream #20910, #20928,
# #20977).
#
# What upstream does:
# - #20910 (37182fe): on machines with enough memory, keep the default
#   Chromium-based browser running with no window (new bin
#   omarchy-launch-browser-prewarm + omarchy-browser-prewarm.service),
#   started from autostart after the D-Bus environment import, so new
#   browser windows and web apps open in tens of milliseconds instead of
#   the hundreds a fresh start takes. --keep-alive-for-test holds the
#   browser open with no window. A new omarchy-restart-browser (v1)
#   restarts the hidden browser after an update unless its windows are
#   open, and omarchy-system stops the service alongside the windows on
#   logout. Menu gets an update.process.browser entry.
# - #20928 (934f7a7): same, on 8 GB machines too: ConditionMemory
#   >=14G becomes >=5G, with the comment updated (the browser settles
#   near 380 MB; 8 GB reports 5.6-7.6 GiB, 4 GB under 4 GiB).
# - #20977 (a60bd27): ask the hidden browser to quit before its service
#   stops (new bin omarchy-cmd-browser-prewarm-stop + an ExecStop line).
#   At startup the browser leaves the service's cgroup for an app scope
#   of its own, so stopping the service kills the zygote and GPU helpers
#   it left behind but never signals the browser, which then aborts with
#   a core dump. Folded in here: without it the prewarm service itself
#   breaks the browser on every stop. The DO NOT BUILD list allowed
#   #20977 only if the prewarm ports genuinely need it; they do.
#
# Fork adaptations:
# - Renamed omarchy -> hexciri throughout (bins, service, i18n keys,
#   OMARCHY_CGROUP_ROOT -> HEXCIRI_CGROUP_ROOT).
# - Service ExecStart/ExecStop use /usr/share/hexciri/bin/ (the fork bin
#   path, same as the tailscale unit), not /usr/bin.
# - The unit is staged at etc/systemd/user/ and installed by
#   place_staged_user_file in install.sh (patches 48/96 convention for
#   user units that must exist at login), NOT at default/systemd/user/:
#   default/systemd/user/ units are only installed by their own installer
#   bin (tailscale), and prewarm has none, autostart starts it. It is
#   installed, NOT enabled: autostart starts it after the D-Bus
#   environment import, and enabling would start it at
#   graphical-session.target before that import. The daemon-reload in
#   the _USER_CHANGED block covers it.
# - autostart.lua: the pin has no omarchy-provision-next-boot line
#   (upstream added it after the pin), so the service start is added
#   after hexciri-provision-first-run instead of being combined with a
#   provision-next-boot line. The D-Bus import already runs first (its
#   own line above), so the ordering upstream wants is kept.
# - Test files skipped (no test/ dir in FORK_OUT).
# - ConditionMemory >=5G (the #20928 net effect), with its comment.
#
# Standalone: bash v2/patches/167-browser-prewarm.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "167-browser-prewarm.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "167-browser-prewarm.sh: $1" >&2; exit 1; }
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
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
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
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}

# --- 1. Prewarm launcher (upstream #20910, renamed) ---
step "Staging hexciri-launch-browser-prewarm (upstream #20910)"
install_new_file "bin/hexciri-launch-browser-prewarm" 755 <<'HEXCIRI_EOF_PREWARM_LAUNCH'
#!/bin/bash

# hexciri:summary=Start the default browser with no window, so it opens instantly later
# hexciri:hidden=true

# Run by hexciri-browser-prewarm.service. The launchers hand each new window to
# a running browser over its singleton socket in tens of milliseconds, where
# starting one takes hundreds.

default_browser=$(hexciri-cmd-default-browser)

# Read Exec= the way hexciri-launch-browser does, so this is the browser the
# launchers would start.
IFS=: read -ra data_dirs <<<"${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
browser=""
for data_dir in "${data_dirs[@]}"; do
  entry="$data_dir/applications/$default_browser"
  [[ -f $entry ]] || continue
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    if [[ $line == Exec=* ]]; then
      browser=${line#Exec=}
      browser=${browser%% *}
      break
    fi
  done <"$entry"
  break
done

# Only a Chromium-based browser stays up this way, and only the browser itself:
# a wrapper in its place may pick a profile the launchers would never reach.
case $(type -P "$browser") in
/usr/bin/chromium | /usr/bin/google-chrome-stable | /usr/bin/brave | /usr/bin/brave-origin | /usr/bin/microsoft-edge-stable) ;;
*) exit 0 ;;
esac

# Without a window, Chromium exits once startup settles and again whenever its
# last window closes. --keep-alive-for-test holds it open through both.
exec "$browser" --no-startup-window --keep-alive-for-test
HEXCIRI_EOF_PREWARM_LAUNCH

# --- 2. Browser restart helper, v1 (upstream #20910, renamed) ---
step "Staging hexciri-restart-browser v1 (upstream #20910)"
install_new_file "bin/hexciri-restart-browser" 755 <<'HEXCIRI_EOF_RESTART_BROWSER'
#!/bin/bash

# hexciri:summary=Restart the browser kept running hidden, unless its windows are open
# hexciri:args=[--quiet]

# The hidden browser keeps running the binary it started from, so an update
# restarts it too. Restarting under open windows would lose their tabs, so it
# waits for them to close, and only a restart someone asked for says so.
unit=hexciri-browser-prewarm.service
pid=$(systemctl --user show --property=MainPID --value "$unit" 2>/dev/null)

# Every window the browser draws, web apps included, belongs to its main
# process. When the windows can't be listed, assume some are open.
if ((pid > 0)); then
  clients=$(hyprctl clients -j 2>/dev/null)
  if [[ $(jq --argjson pid "$pid" 'any(.[]; .pid == $pid)' <<<"$clients" 2>/dev/null) != "false" ]]; then
    if [[ ${1:-} != "--quiet" ]]; then
      hexciri-notification-send -g 󰖟 "$(hexciri-i18n browser.restartCloseWindows)"
    fi
    exit 0
  fi
fi

systemctl --user restart "$unit" 2>/dev/null || true
HEXCIRI_EOF_RESTART_BROWSER

# --- 3. Browser prewarm stop helper (upstream #20977, renamed) ---
step "Staging hexciri-cmd-browser-prewarm-stop (upstream #20977)"
install_new_file "bin/hexciri-cmd-browser-prewarm-stop" 755 <<'HEXCIRI_EOF_PREWARM_STOP'
#!/bin/bash

# hexciri:summary=Ask the browser kept running hidden to quit before its service stops
# hexciri:hidden=true

# Run as ExecStop of hexciri-browser-prewarm.service with its $MAINPID. At
# startup the browser moves itself into an app-*.scope of its own, so stopping
# the service kills the zygote and GPU helpers it left behind but never signals
# the browser, which then aborts with a core dump. Asked first, while its
# helpers are still alive, it shuts down cleanly. ExecStop runs inside the
# service's cgroup, so the browser is the process that has left it.
main=${MAINPID:-}
[[ -n $main ]] || exit 0
cgroup_root=${HEXCIRI_CGROUP_ROOT:-/sys/fs/cgroup}
unit_cgroup=$(</proc/$$/cgroup)
unit_procs="$cgroup_root/${unit_cgroup#0::/}/cgroup.procs"

left_unit() {
  [[ -e /proc/$1 ]] && ! grep -qx "$1" "$unit_procs"
}

browsers=()
if left_unit "$main"; then
  # Started straight into the browser, as Arch's chromium script does with
  # exec. Its own children, like an extension's native messaging host, quit
  # with it.
  browsers=("$main")
else
  # A vendor wrapper, like the one brave-origin ships, runs the browser as its
  # child and doesn't pass signals on.
  for pid in $(pgrep -P "$main"); do
    if left_unit "$pid"; then
      browsers+=("$pid")
    fi
  done
fi
(( ${#browsers[@]} )) || exit 0

kill -TERM "${browsers[@]}" 2>/dev/null

# Within the user manager's 2s DefaultTimeoutStopSec, after which systemd
# kills it anyway.
for _ in {1..15}; do
  kill -0 "${browsers[@]}" 2>/dev/null || exit 0
  sleep 0.1
done
HEXCIRI_EOF_PREWARM_STOP

# --- 4. Prewarm user unit (upstream #20910 + #20928 + #20977, renamed) ---
# Staged at etc/systemd/user/ (fork convention for user units installed at
# login, patches 48/96), not default/systemd/user/; see the header.
step "Staging hexciri-browser-prewarm.service (upstream #20910/#20928/#20977)"
install_new_file "etc/systemd/user/hexciri-browser-prewarm.service" 644 <<'HEXCIRI_EOF_PREWARM_SERVICE'
[Unit]
Description=Keep the default browser running hidden so it opens instantly
# Started by default/hypr/autostart.lua once Hyprland's environment is
# imported, since the browser keeps it all session. Mask the unit to turn it off.
After=graphical-session.target
PartOf=graphical-session.target
ConditionEnvironment=WAYLAND_DISPLAY
# The browser settles near 380 MB, which 8 GB can spare: that reports 5.6-7.6
# GiB as graphics takes up to 2 GB of it, where 4 GB reports under 4 GiB.
ConditionMemory=>=5G

[Service]
Type=exec
ExecStart=/usr/share/hexciri/bin/hexciri-launch-browser-prewarm
# The browser leaves this cgroup at startup, so it is asked to quit before
# systemd kills the helpers it needs to shut down cleanly.
ExecStop=/usr/share/hexciri/bin/hexciri-cmd-browser-prewarm-stop
StandardOutput=null
StandardError=null
Restart=on-failure
HEXCIRI_EOF_PREWARM_SERVICE

# --- 5. FORK_OUT edits ---
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 167 FORK_OUT edit failed"; }
import json, re, sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-system",
     "  # Proceed as soon as apps exit, with a bound for unresponsive windows.\n"
     "  timeout 2s hexciri-hyprland-window-close-all --wait\n",
     "  # Proceed as soon as apps exit, with a bound for unresponsive windows. The\n"
     "  # hidden browser outlives its windows, so it is stopped alongside them.\n"
     "  systemctl --user stop --no-block hexciri-browser-prewarm.service 2>/dev/null\n"
     "  timeout 2s hexciri-hyprland-window-close-all --wait\n",
     "system: stop the hidden browser on logout"),
    ("bin/hexciri-update",
     "  # share the update's one authorization like every step before them.\n"
     "  hexciri-update-aur-pkgs\n",
     "  # share the update's one authorization like every step before them.\n"
     "  hexciri-update-aur-pkgs\n"
     "\n"
     "  # A hidden browser would otherwise run the version it started with until logout.\n"
     "  hexciri-restart-browser --quiet\n",
     "update: restart the hidden browser after AUR packages"),
    ("default/hypr/autostart.lua",
     '  hl.exec_cmd("hexciri-provision-first-run")\n',
     '  hl.exec_cmd("hexciri-provision-first-run")\n'
     '  -- The hidden browser keeps the environment it starts with all session, so\n'
     '  -- it starts after the D-Bus import above, out of the way of the first frame.\n'
     '  hl.exec_cmd("sleep 2; systemctl --user start hexciri-browser-prewarm.service")\n',
     "autostart: start the hidden browser after the D-Bus import"),
    ("default/i18n/en/cli.json",
     '  "browser.notFoundHint": "Install a browser or set one with: hexciri default browser <browser>",\n',
     '  "browser.notFoundHint": "Install a browser or set one with: hexciri default browser <browser>",\n'
     '  "browser.restartCloseWindows": "Close the browser\'s windows to restart it",\n',
     "cli.json: browser.restartCloseWindows string"),
    ("default/i18n/en/menu.json",
     '  "update.channel.dev": {\n'
     '    "label": "Dev"\n'
     '  },\n'
     '  "update.process.hyprsunset": {\n',
     '  "update.channel.dev": {\n'
     '    "label": "Dev"\n'
     '  },\n'
     '  "update.process.browser": {\n'
     '    "label": "Browser"\n'
     '  },\n'
     '  "update.process.hyprsunset": {\n',
     "menu.json: update.process.browser entry"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

# menu.jsonc: insert the browser row before the hyprsunset row. Line-based,
# so the Nerd Font icon glyph on the hyprsunset row is never retyped.
menu_path = root + "/default/hexciri/hexciri-menu.jsonc"
menu_raw = open(menu_path).read()
browser_row = '  "update.process.browser": {"icon":"","label":"Browser","action":"hexciri-restart-browser"},\n'
if browser_row in menu_raw:
    print("menu.jsonc: update.process.browser entry: already present, skipping")
else:
    lines = menu_raw.splitlines(keepends=True)
    idx = next((i for i, l in enumerate(lines) if '"update.process.hyprsunset"' in l), None)
    if idx is None:
        print("ERROR: anchor not found in default/hexciri/hexciri-menu.jsonc: update.process.hyprsunset", file=sys.stderr)
        sys.exit(1)
    lines.insert(idx, browser_row)
    with open(menu_path, "w") as f:
        f.write("".join(lines))
    changed.append("menu.jsonc: update.process.browser entry")

# The i18n files and the menu jsonc must still parse.
for rel in ("default/i18n/en/cli.json", "default/i18n/en/menu.json"):
    try:
        json.loads(open(root + "/" + rel).read())
    except Exception as e:
        print("ERROR: %s does not parse after the prewarm edit: %s" % (rel, e), file=sys.stderr)
        sys.exit(1)
menu_raw = open(menu_path).read()
menu_stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', menu_raw, flags=re.M)
menu_stripped = re.sub(r',(\s*[}\]])', r'\1', menu_stripped)
try:
    menu_parsed = json.loads(menu_stripped)
except Exception as e:
    print("ERROR: menu jsonc does not parse after the prewarm edit: %s" % e, file=sys.stderr)
    sys.exit(1)
for _r in ('apps', 'appearance', 'trigger', 'setup', 'install', 'remove', 'update', 'learn', 'system'):
    if _r not in menu_parsed:
        print("ERROR: menu jsonc missing root entry %s after the prewarm edit" % _r, file=sys.stderr)
        sys.exit(1)

for label in changed:
    print("patched: %s" % label)
print("prewarm FORK_OUT edits: %d applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 6. install.sh edit: install the prewarm user unit at login ---
# The unit is staged at etc/systemd/user/ by section 4 above. Installed,
# not enabled: autostart starts it after the D-Bus environment import.
# The daemon-reload in the _USER_CHANGED block below covers it.
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 167 install.sh edit failed"; }
import sys
installer_dir = sys.argv[1]
fp = installer_dir + "/install.sh"
s = open(fp).read()
old = (
    'place_staged_user_file "etc/systemd/user/hexciri-clock-resync.timer" '
    '"$HOME/.config/systemd/user/hexciri-clock-resync.timer" 644 _USER_CHANGED\n'
)
new = old + (
    '# Patch 167: browser prewarm user unit (upstream #20910/#20928/#20977).\n'
    '# Installed, not enabled: autostart starts it after the D-Bus import,\n'
    '# and enabling would start it at graphical-session.target before that\n'
    '# import. The daemon-reload in the _USER_CHANGED block below covers it.\n'
    'place_staged_user_file "etc/systemd/user/hexciri-browser-prewarm.service" '
    '"$HOME/.config/systemd/user/hexciri-browser-prewarm.service" 644 _USER_CHANGED\n'
)
if new in s:
    print("install.sh: prewarm unit place step: already present, skipping")
elif s.count(old) != 1:
    print("ERROR: anchor not found exactly once in install.sh (count %d): clock-resync timer place step" % s.count(old), file=sys.stderr)
    sys.exit(1)
else:
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    print("patched: install.sh: prewarm unit place step")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
for _bin in hexciri-launch-browser-prewarm hexciri-restart-browser hexciri-cmd-browser-prewarm-stop hexciri-system hexciri-update; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 167 edit"
grep -q 'hexciri-cmd-default-browser' "$FORK_OUT/bin/hexciri-launch-browser-prewarm" || die "prewarm launcher lost the default-browser lookup"
grep -q '/usr/bin/brave-origin' "$FORK_OUT/bin/hexciri-launch-browser-prewarm" || die "prewarm launcher lost the brave-origin case"
grep -q 'hexciri-browser-prewarm.service' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser lost the prewarm unit"
grep -q 'browser.restartCloseWindows' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser lost the close-windows string"
grep -q 'HEXCIRI_CGROUP_ROOT' "$FORK_OUT/bin/hexciri-cmd-browser-prewarm-stop" || die "prewarm-stop lost the HEXCIRI_CGROUP_ROOT override"
grep -q 'ExecStart=/usr/share/hexciri/bin/hexciri-launch-browser-prewarm' "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service" || die "prewarm unit ExecStart is not the fork bin path"
grep -q 'ExecStop=/usr/share/hexciri/bin/hexciri-cmd-browser-prewarm-stop' "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service" || die "prewarm unit lost the ExecStop helper"
grep -q 'ConditionMemory=>=5G' "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service" || die "prewarm unit is not the 8 GB (>=5G) threshold"
grep -q 'hexciri-browser-prewarm.service' "$FORK_OUT/bin/hexciri-system" || die "system lost the prewarm stop on logout"
grep -q 'hexciri-restart-browser --quiet' "$FORK_OUT/bin/hexciri-update" || die "update lost the hidden-browser restart"
grep -q 'hexciri-browser-prewarm.service' "$FORK_OUT/default/hypr/autostart.lua" || die "autostart lost the prewarm start"
grep -q 'browser.restartCloseWindows' "$FORK_OUT/default/i18n/en/cli.json" || die "cli.json lost browser.restartCloseWindows"
grep -q 'update.process.browser' "$FORK_OUT/default/i18n/en/menu.json" || die "menu.json lost update.process.browser"
grep -q 'update.process.browser' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || die "menu.jsonc lost update.process.browser"
grep -q 'hexciri-browser-prewarm.service' "$INSTALLER_DIR/install.sh" || die "install.sh lost the prewarm unit place step"
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-launch-browser-prewarm" "$FORK_OUT/bin/hexciri-restart-browser" "$FORK_OUT/bin/hexciri-cmd-browser-prewarm-stop" "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service"; then
  die "upstream 'omarchy' reference survived in a prewarm file"
fi
printf 'browser prewarm patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 167: hidden browser prewarm (upstream #20910/#20928/#20977; >=5G, ExecStop quit, autostart start, update restart)"
