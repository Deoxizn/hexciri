#!/usr/bin/env bash
# Hexciri fork patch 176: bang searches open a tab in the open browser window
# instead of a new window.
#
# Devi (2026-12-05): a bang search ("!g hexciri") opens a new Brave window
# even when Brave is already open; it should open a tab in the open window
# and only open a new window when none is open.
#
# What forces the new window: Bangs.js itself only resolves URLs, it never
# launches anything. Both callers (nyxiri-menu Menu.qml openBang and the
# dock AppGrid.qml openBang, patch 175) run
# `hexciri-launch-browser <url>`, which tries
# hexciri-cmd-browser-handoff first: it hands the URL to the default
# profile's singleton socket, and falls back to a cold launch when that
# fails. Nothing in the repo forces a window: the brave-origin wrapper only
# prepends the flags file's flags, and the repo only writes allowlisted
# --enable-features lines there (patch 66), so no --new-window is in play.
# The handoff misses the running instance whenever the visible window lives
# in another process than the default profile's socket owner: the windowless
# prewarm process (patch 167, --no-startup-window --keep-alive-for-test)
# holds the default socket, so the URL lands on a process with no windows
# and Chromium opens a window instead of a tab.
#
# Fix, in the shared launcher both callers already use, so no plugin change
# and no version skew (Bangs.js is untouched in both repos, still
# byte-identical; Menu.qml and AppGrid.qml keep calling
# hexciri-launch-browser exactly as before):
#   * New bin hexciri-cmd-browser-handoff-window: given a browser command,
#     a window class, and a URL, it finds a window of that browser with
#     hyprctl, reads the window process's command line for its
#     user-data-dir (default profile when absent), and delivers the URL to
#     that process's singleton socket, requiring an ACK. It never launches
#     anything itself. Exit 1 on any failure (no window, no hyprctl/jq,
#     unknown browser, no socket, no ACK) so the caller falls back.
#   * hexciri-launch-browser tries the window handoff first whenever a URL
#     is present and the launch is not --private, and only then runs the
#     plain handoff and cold launch as before. A private launch always
#     opens its own window, so it never takes the tab path. The focus block
#     at the end is unchanged and still runs after a tab opens.
#
# This edits FORK_OUT/bin/hexciri-launch-browser (upstream pin 94a8c3c,
# renamed) and creates FORK_OUT/bin/hexciri-cmd-browser-handoff-window.
# No other live patch touches launch-browser. On a tree that already has
# the window handoff it is a no-op. A present file whose anchors drifted
# dies loud instead of shipping half-patched.
#
# Standalone: bash v2/patches/176-bang-browser-tab.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: bang-browser-tab-work/sim/sim176.py builds a minimal FORK_OUT from
# the pinned upstream files (launch-browser, cmd-browser-handoff,
# cmd-default-browser, with the fork rename map applied), runs this patch
# twice (apply + no-op re-run), and checks the helper against a stubbed
# hyprctl + a fake singleton socket (window open + ACK -> exit 0 with the
# URL delivered; no window / no socket / no ACK / web-app window only ->
# exit 1), and the patched launch-browser end to end (window open -> tab
# path taken, handoff and cold launch never run; no window -> plain
# handoff runs; --private -> tab path skipped). No browser on the VM, so
# the socket server is a stub; the live check is Devi's machine: a bang
# with Brave open opens a tab, with Brave closed opens a window.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "176-bang-browser-tab.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "176-bang-browser-tab.sh: $1" >&2; exit 1; }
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

# --- 1. Window-targeted handoff helper ---
step "Staging hexciri-cmd-browser-handoff-window"
install_new_file "bin/hexciri-cmd-browser-handoff-window" 755 <<'HEXCIRI_EOF_HANDOFF_WINDOW'
#!/bin/bash

# hexciri:summary=Hand a URL to the browser window that is already open, as a tab
# hexciri:args=<browser-command> <window-class> <url>
# hexciri:hidden=true

# A URL for a browser that already has a window belongs in that window as a
# tab, not in a new window. The plain handoff (hexciri-cmd-browser-handoff)
# hands it to the default profile's singleton socket, which is the windowless
# prewarm process when the visible window lives in another process, so the
# URL opens a window instead. Go to the window itself: find a window of the
# browser, read its process's command line for its user-data-dir, and
# deliver the URL to that process's singleton socket. Exit 1 on any failure
# so the caller falls back to the plain handoff and cold launch, which still
# open the URL.

set -u
browser_exec=${1:-}
win_class=${2:-}
url=${3:-}
[[ -n $browser_exec && -n $url ]] || exit 1
command -v hyprctl >/dev/null 2>&1 || exit 1
command -v jq >/dev/null 2>&1 || exit 1

# Only the browsers themselves: a wrapper in their place may pick a profile
# or add flags of its own, which only running it can honour. Same mapping as
# hexciri-cmd-browser-handoff, so the socket path agrees with it.
config="${XDG_CONFIG_HOME:-$HOME/.config}"
case $(type -P "$browser_exec") in
/usr/bin/chromium) profile=chromium ;;
/usr/bin/google-chrome-stable) profile=google-chrome ;;
/usr/bin/brave) profile=BraveSoftware/Brave-Browser ;;
/usr/bin/brave-origin) profile=BraveSoftware/Brave-Origin ;;
/usr/bin/microsoft-edge-stable) profile=microsoft-edge ;;
*) exit 1 ;;
esac
default_data="$config/$profile"

# Window classes of this browser: the class the desktop entry declares,
# then the binary name. A web-app window (brave-youtube.com__-Default) is
# not a browser window, so it never matches: a URL for one opens a new
# window of the browser, which is the right answer when no normal window
# is open.
basename_exec=$(basename "$browser_exec")
[[ -n $win_class ]] || win_class="$basename_exec"
clients=$(hyprctl clients -j 2>/dev/null) || exit 1
[[ -n $clients ]] || exit 1
pid=$(jq -r --arg c1 "$win_class" --arg c2 "$basename_exec" \
  '[.[] | select(.class == $c1 or .class == $c2) | .pid] | first // empty' \
  <<<"$clients") || exit 1
[[ -n $pid ]] || exit 1

# The window's process command line carries its user-data-dir when it has
# one; otherwise it runs the default profile. A relative data dir is
# relative to the process's cwd.
cmdline=$(tr '\0' '\n' < "/proc/$pid/cmdline" 2>/dev/null) || exit 1
data_dir=$(printf '%s\n' "$cmdline" | sed -n -e 's/^--user-data-dir=//p' -e '/^--user-data-dir$/{n;p;}' | head -1)
[[ -n $data_dir ]] || data_dir="$default_data"
case $data_dir in
/*) ;;
*) data_dir=$(readlink -f "/proc/$pid/cwd/$data_dir" 2>/dev/null) || exit 1 ;;
esac

# The socket lives in a /tmp dir, which another user could recreate once a
# crashed browser's is cleaned away, so only a socket of our own gets the URL.
socket="$data_dir/SingletonSocket"
[[ -S $socket && -O $socket ]] || exit 1

reply=$({
  printf 'START\0%s\0browser' "$PWD"
  printf '\0%s' "$url"
} | socat -t2 - "UNIX-CONNECT:$socket" 2>/dev/null)

[[ $reply == "ACK" ]]
HEXCIRI_EOF_HANDOFF_WINDOW

# --- 2. launch-browser: try the window handoff first ---
step "Trying the open window first in hexciri-launch-browser"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 176 launch-browser edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/bin/hexciri-launch-browser"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _replace_once(text, old, new, where):
    if text.count(old) != 1:
        _die("anchor occurs %d times in %s, want exactly 1: %s" % (text.count(old), where, old.splitlines()[0][:80]))
    return text.replace(old, new, 1)


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

MARKER = "hexciri-cmd-browser-handoff-window"
NEW_CALL = 'hexciri-cmd-browser-handoff-window "$browser_exec" "$browser_class" "$url"'
GUARDED = "if (( ! opened_tab )) && ! hexciri-cmd-browser-handoff "
if NEW_CALL in raw and GUARDED in raw:
    print("launch-browser: window handoff already present, skipping")
elif NEW_CALL in raw or GUARDED in raw or MARKER in raw:
    # Half of the edit is present (a hand edit, or a failed earlier run):
    # neither the old block nor the full new block is intact, so refuse to
    # guess instead of shipping a half-patched launcher.
    _die("launch-browser has a partial window handoff, refusing to guess")
else:
    raw = _replace_once(raw, r'''if ! hexciri-cmd-browser-handoff "$browser_exec" "${@/--private/$private_flag}"; then
  systemd-run --user --quiet --collect --unit="hexciri-browser-$(date +%s%N)" \
    --property=StandardOutput=null --property=StandardError=null \
    uwsm-app -- "$browser_exec" "${@/--private/$private_flag}"
fi

url=""
for argument in "$@"; do
  if [[ $argument != "--private" ]]; then
    url=$argument
    break
  fi
done''',
                        r'''# The URL itself, pulled up from below: a URL for a browser that already has
# a window goes to that window's own process as a tab (see below), not
# through the default profile's handoff, which lands on the windowless
# prewarm process when the visible window lives in another process and so
# opens a window instead.
url=""
for argument in "$@"; do
  if [[ $argument != "--private" ]]; then
    url=$argument
    break
  fi
done

# A private launch always opens its own window, so it never takes the tab
# path. Any failure here falls through to the plain handoff and cold launch
# below, which still open the URL.
opened_tab=0
if [[ -n $url && " $* " != *" --private "* ]] && hexciri-cmd-browser-handoff-window "$browser_exec" "$browser_class" "$url"; then
  opened_tab=1
fi

if (( ! opened_tab )) && ! hexciri-cmd-browser-handoff "$browser_exec" "${@/--private/$private_flag}"; then
  systemd-run --user --quiet --collect --unit="hexciri-browser-$(date +%s%N)" \
    --property=StandardOutput=null --property=StandardError=null \
    uwsm-app -- "$browser_exec" "${@/--private/$private_flag}"
fi''', target)
    with open(target, "w", encoding="utf-8") as f:
        f.write(raw)
    print("patched: window handoff first in bin/hexciri-launch-browser")

with open(target, encoding="utf-8") as f:
    raw = f.read()
if raw.count(MARKER) != 1:
    _die("window handoff marker occurs %d times after edit" % raw.count(MARKER))
if raw.count("opened_tab") != 3:
    _die("opened_tab occurs %d times after edit, want 3" % raw.count("opened_tab"))
if "\nif ! hexciri-cmd-browser-handoff " in raw:
    _die("unguarded plain handoff still present after edit")
if raw.count('url=""') != 1:
    _die("url extraction occurs %d times after edit, want 1" % raw.count('url=""'))
print("launch-browser validates (%d lines)" % len(raw.splitlines()))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# bash syntax check on both touched scripts: a bad edit here would break
# every browser launch from the shell.
bash -n "$FORK_OUT/bin/hexciri-cmd-browser-handoff-window" || die "bash -n failed on bin/hexciri-cmd-browser-handoff-window"
bash -n "$FORK_OUT/bin/hexciri-launch-browser" || die "bash -n failed on bin/hexciri-launch-browser"

# The helper must name the window lookup and the socket delivery, and the
# launcher must still reach the plain handoff and the cold launch.
for needle in 'hyprctl clients -j' 'SingletonSocket' 'socat -t2'; do
  grep -q "$needle" "$FORK_OUT/bin/hexciri-cmd-browser-handoff-window" || die "handoff-window lost $needle"
done
for needle in 'hexciri-cmd-browser-handoff-window' 'hexciri-cmd-browser-handoff' 'uwsm-app -- '; do
  grep -q "$needle" "$FORK_OUT/bin/hexciri-launch-browser" || die "launch-browser lost $needle"
done

printf 'bang browser tab patch: %d edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 176: bang searches open a tab in the open browser window"
