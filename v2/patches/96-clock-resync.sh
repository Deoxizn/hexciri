#!/usr/bin/env bash
# Hexciri fork patch 96: catch the bar clock up on time and zone changes.
# Port of upstream PR #20255.
#
# Upstream ships: two new user units (default/systemd/user/
# omarchy-clock-resync.service + .timer), a first-run enable of the
# timer, a migration that enables it on existing installs, resync()
# on the clock's BarWidget/Panel/WallClock, and docs. The fork
# adaptations:
# - Units are renamed hexciri-clock-resync.{service,timer} and staged
#   under FORK_OUT/etc/systemd/user/ (patch 48's precedent), NOT
#   default/systemd/user/: the fork copies only one file from that
#   upstream dir (the tailscale unit), and the patch-79 placement step
#   is the vehicle that actually installs etc/ files to the live
#   system. This patch extends that step (patch 80's precedent) so the
#   timer is enabled on fresh installs AND on existing installs at the
#   next hexciri update -- that replaces both the first-run enable
#   (install/user/first-run/ is not in the fork) and the migration
#   (upstream migrations are not copied).
# - The service calls the shell by its fork path and BOTH clock
#   targets, each with -q (best-effort: -q returns success even when
#   the shell, target, method or arguments are unavailable, so a
#   missing target is a silent no-op, not a failed unit):
#     ExecStart=/usr/share/hexciri/bin/hexciri-shell -q hexciri.clock resync
#     ExecStart=/usr/share/hexciri/bin/hexciri-shell -q pizza.dirty.clock resync
#   The stock clock (hexciri.clock) is always present in a base
#   install; the Nyxiri clock (pizza.dirty.clock, Deoxizn/omarchy-clock
#   nyx branch) is opt-in and does NOT expose resync yet (nyx
#   73aedc47 has no resync anywhere), so the second line is inert
#   until the Nyxiri clock gains it -- that is a Nyxiri-repo change,
#   not a fork change, and it is flagged as follow-up, not done here.
#   Calling both is safe and covers both bar choices with one timer.
# - ConditionEnvironment is HEXCIRI_PATH (the renamed shell checks
#   HEXCIRI_PATH), not upstream's OMARCHY_PATH.
# - Docs (docs/file-layout.md, docs/omarchy-shell.md) are not ported:
#   docs/ is not copied into the fork.
# - Upstream's test changes (test/shell.d/) are not ported: test/ is
#   not in the fork. The sim for this patch diffs the patched QML
#   byte-for-byte against upstream's merged files (modulo the rename)
#   instead, and checks the units with systemd-analyze verify.
#
# Mechanism (unchanged from upstream): the timer sets
# OnClockChange=yes and OnTimezoneChange=yes. The kernel cancels the
# user manager's TFD_TIMER_CANCEL_ON_SET timerfd on a resume, an NTP
# step or `timedatectl set-time`, and the manager watches
# /etc/localtime, so one timer reacts to every case with no resident
# process and no poll. resync() re-reads the time and re-arms the next
# tick without resetting a browsed calendar month (unlike refresh()).
#
# Requires patch 79's placement section to already be present in
# v2/install.sh at apply time (apply.sh runs patches in numeric order,
# so 79 runs first). If an anchor is missing, this patch dies loudly
# rather than silently doing nothing.
#
# Idempotency: staged unit files are written only when absent (or
# byte-identical); the QML edits and the install.sh edits print
# "already present, skipping" on re-run and change nothing. A second
# run is 0 edits, byte-identical.
#
# Standalone: bash v2/patches/96-clock-resync.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "96-clock-resync.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "96-clock-resync.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins). (Patch 48's idiom.)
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

# --- 1. Stage the clock-resync user units under FORK_OUT/etc/ ---
# (Patch 48's precedent: etc/systemd/user/ is what the patch-79
# placement step installs to the live system.)
step "Staging clock-resync user units"
install_new_file "etc/systemd/user/hexciri-clock-resync.service" 644 <<'HEXCIRI_EOF_CLOCK_RESYNC_SERVICE'
[Unit]
Description=Resync the bar clock after the system clock jumped
# The same environment hexciri-sleep-lock waits for: the IPC call finds the
# running shell through HEXCIRI_PATH and WAYLAND_DISPLAY. -q makes a shell that
# is not running, or still starting, a success rather than a failed unit.
ConditionEnvironment=HEXCIRI_PATH
ConditionEnvironment=WAYLAND_DISPLAY

[Service]
Type=oneshot
ExecStart=/usr/share/hexciri/bin/hexciri-shell -q hexciri.clock resync
ExecStart=/usr/share/hexciri/bin/hexciri-shell -q pizza.dirty.clock resync
HEXCIRI_EOF_CLOCK_RESYNC_SERVICE
install_new_file "etc/systemd/user/hexciri-clock-resync.timer" 644 <<'HEXCIRI_EOF_CLOCK_RESYNC_TIMER'
[Unit]
Description=Watch for the system clock jumping
# Nothing to count down: OnClockChange= waits on a timerfd the user manager
# already holds, so the timer costs no process and no wakeups. The kernel
# cancels that timerfd when CLOCK_REALTIME jumps against CLOCK_MONOTONIC, which
# is what a resume from suspend does as well as a clock being set.
PartOf=graphical-session.target

[Timer]
OnClockChange=yes
# A zone change leaves the label on the old zone until the next tick. systemd
# watches the /etc/localtime link itself, so this fires when the link is
# replaced, as timedatectl set-timezone and ln -sf both do.
OnTimezoneChange=yes

[Install]
WantedBy=graphical-session.target
HEXCIRI_EOF_CLOCK_RESYNC_TIMER

# --- 2. Add resync() to the stock clock (BarWidget / Panel / WallClock) ---
# The python block prints one "patched: ..." line per file (or an
# "already present, skipping" line); output goes through a temp file,
# not straight to $_patch_log, so a trailing info line cannot clobber
# it (patch 50's pattern). All three files are validated in memory
# BEFORE any of them is written, so a failed anchor can never leave a
# half-edited clock behind.
step "Adding resync() to the stock clock"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 96 QML edit failed"; }
import sys

root = sys.argv[1]

BAR = root + "/shell/plugins/panels/clock/BarWidget.qml"
PANEL = root + "/shell/plugins/panels/clock/Panel.qml"
WALL = root + "/shell/plugins/panels/clock/WallClock.qml"

BAR_REFRESH = '''  function refresh() {
    displayDate = new Date()
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh()
  }
'''
BAR_RESYNC = '''  function refresh() {
    displayDate = new Date()
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh()
  }

  // The timer stops during suspend, so after a wake the label kept the time
  // from before it for up to a minute. Resyncing re-reads the time and arms
  // its next tick from now, and onDateChanged below puts the result on the
  // label. Unlike refresh() this leaves a month the user is browsing in the
  // calendar where it is.
  function resync() {
    clock.resync()
    if (panelLoader.item && panelLoader.item.resync) panelLoader.item.resync()
  }
'''
BAR_IPC = '    function refresh(): void { root.broadcast("refresh") }'
BAR_IPC_RESYNC = ('    function refresh(): void { root.broadcast("refresh") }\n'
                  '    function resync(): void { root.broadcast("resync") }')

PANEL_REFRESH = '''  function refresh() {
    root.today = new Date()
    root.goToToday()
  }
'''
PANEL_RESYNC = '''  function refresh() {
    root.today = new Date()
    root.goToToday()
  }

  // The same catch-up for the calendar's own clock, which is how today moves
  // after a sleep that crossed midnight. Its onDateChanged keeps a browsed
  // month, where refresh() would send it back to today.
  function resync() {
    clock.resync()
  }
'''

WALL_ANCHOR = "  onStepChanged: arm()"
WALL_RESYNC = '''  // A timer started before suspend keeps counting down that old interval, so
  // after a wake (or a stepped system clock) the label stays stale until the
  // next tick. Re-read now and arm the next tick from here.
  function resync() {
    date = new Date()
    arm()
  }

  onStepChanged: arm()'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _read(path):
    try:
        with open(path) as f:
            return f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot add resync()" % path)


bar = _read(BAR)
panel = _read(PANEL)
wall = _read(WALL)

# BarWidget: resync() after refresh(), IPC resync after IPC refresh.
if 'function resync()' in bar and BAR_IPC_RESYNC in bar:
    print("BarWidget.qml resync already present, skipping")
else:
    if bar.count(BAR_REFRESH) != 1:
        _die('BarWidget refresh() anchor occurs %d times, want exactly 1' % bar.count(BAR_REFRESH))
    if bar.count(BAR_IPC) != 1:
        _die('BarWidget IPC refresh anchor occurs %d times, want exactly 1' % bar.count(BAR_IPC))
    if 'function resync()' in bar or 'broadcast("resync")' in bar:
        _die('BarWidget already half-patched (resync present but IPC resync missing, or vice versa)')
    bar = bar.replace(BAR_REFRESH, BAR_RESYNC, 1)
    bar = bar.replace(BAR_IPC, BAR_IPC_RESYNC, 1)
    print("patched: BarWidget.qml resync() + IPC resync")

# Panel: resync() after refresh().
if 'function resync()' in panel:
    print("Panel.qml resync already present, skipping")
else:
    if panel.count(PANEL_REFRESH) != 1:
        _die('Panel refresh() anchor occurs %d times, want exactly 1' % panel.count(PANEL_REFRESH))
    panel = panel.replace(PANEL_REFRESH, PANEL_RESYNC, 1)
    print("patched: Panel.qml resync()")

# WallClock: resync() before onStepChanged.
if 'function resync()' in wall:
    print("WallClock.qml resync already present, skipping")
else:
    if wall.count(WALL_ANCHOR) != 1:
        _die('WallClock onStepChanged anchor occurs %d times, want exactly 1' % wall.count(WALL_ANCHOR))
    wall = wall.replace(WALL_ANCHOR, WALL_RESYNC, 1)
    print("patched: WallClock.qml resync()")

# Validate the edited text BEFORE writing anything.
for label, text, needle in (
        ("BarWidget.qml", bar, BAR_IPC_RESYNC),
        ("Panel.qml", panel, "  function resync() {\n    clock.resync()\n  }"),
        ("WallClock.qml", wall, "  function resync() {\n    date = new Date()\n    arm()\n  }")):
    # Count definitions only: the BarWidget IPC line is
    # "function resync(): void", not a definition, so key on the
    # opening brace.
    if text.count("function resync() {") != 1:
        _die('%s has %d resync() definitions, want exactly 1' % (label, text.count("function resync() {")))
    if needle not in text:
        _die('%s lacks its resync body after edit' % label)
if bar.count(BAR_REFRESH) != 1 or panel.count(PANEL_REFRESH) != 1:
    _die('refresh() anchor changed by the edit, refusing to write')

with open(BAR, "w") as f:
    f.write(bar)
with open(PANEL, "w") as f:
    f.write(panel)
with open(WALL, "w") as f:
    f.write(wall)
print("QML edits verified (one resync() per file, refresh() anchors intact)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. Extend the placement step: place the units, enable the timer ---
# Same temp-file pattern as step 2. Two insertions, both anchored on
# patch 79's text (never on patch 95's, so the two patches stay
# order-independent): the place calls go right after the icons-sync
# place calls (before the `if [ "$_USER_CHANGED" = "1" ]` block that
# reads the flag), and the enable block goes right after that block's
# closing fi (anchored on its unique no-user-bus warn line).
step "Extending the placement step for the clock-resync timer"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 96 install.sh edit failed"; }
import sys

repo = sys.argv[1]
installer = repo + "/v2/install.sh"

MARKER = "# --- Patch 96: clock-resync timer enable ---"
PLACE_ANCHOR = ('place_staged_user_file "etc/systemd/user/hexciri-icons-sync.path" "$HOME/.config/systemd/user/hexciri-icons-sync.path" 644 _USER_CHANGED\n'
                'place_staged_user_file "etc/systemd/user/hexciri-icons-sync.service" "$HOME/.config/systemd/user/hexciri-icons-sync.service" 644 _USER_CHANGED')
PLACE_NEW = (PLACE_ANCHOR + '\n'
             '# Patch 96: clock-resync user units (enable block below). Placed\n'
             '# like the icons-sync units above; the timer is what gets\n'
             '# enabled, the service only ever runs off the timer.\n'
             'place_staged_user_file "etc/systemd/user/hexciri-clock-resync.service" "$HOME/.config/systemd/user/hexciri-clock-resync.service" 644 _USER_CHANGED\n'
             'place_staged_user_file "etc/systemd/user/hexciri-clock-resync.timer" "$HOME/.config/systemd/user/hexciri-clock-resync.timer" 644 _USER_CHANGED')
ENABLE_ANCHOR = ('    warn "no user systemd bus, icons-sync units installed but not enabled (run by hand after login: systemctl --user enable --now hexciri-icons-sync.path)"\n'
                 '  fi\n'
                 'fi')
ENABLE_NEW = (ENABLE_ANCHOR + '\n'
              '# --- Patch 96: clock-resync timer enable ---\n'
              '# Enable the timer the place calls above installed. The\n'
              '# icons-sync block above already daemon-reloaded when\n'
              '# _USER_CHANGED is set, so this only enables: it fires when\n'
              '# the units changed this run OR when the timer was placed by\n'
              '# an earlier run but never enabled (e.g. the first placement\n'
              '# ran with no user bus). Best-effort like the restarts: a\n'
              '# failed enable only warns. The timer costs no process and\n'
              '# no wakeups (OnClockChange/OnTimezoneChange only); enable\n'
              '# --now also starts it so the watch is armed in this\n'
              '# session, not just at the next login.\n'
              'if systemctl --user show-environment >/dev/null 2>&1; then\n'
              '  if [ "$_USER_CHANGED" = "1" ] || ! systemctl --user is-enabled --quiet hexciri-clock-resync.timer 2>/dev/null; then\n'
              '    systemctl --user enable --now hexciri-clock-resync.timer 2>/dev/null && info "Enabled clock-resync timer (bar clock catches up after resume / clock or zone change)" || warn "could not enable hexciri-clock-resync.timer, run by hand: systemctl --user enable --now hexciri-clock-resync.timer"\n'
              '  fi\n'
              'fi')

PLACEMENT_MARKER = "# --- Place staged system configs (patches 38, 39, 48, 55, 62, 63, 64, 65) ---"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)

def _write_atomic(path, text):
    # Patch 105: atomic write (temp file in the same dir + os.replace).
    # A truncate-and-rewrite of v2/install.sh while bash is executing it
    # invalidates bash's file offset and crashes the running installer
    # (Dec 1 2026 laptop update + Dec 3 2026 fresh bootstrap both died at
    # the menu-jsonc heredoc, install.sh line 3288). os.replace swaps the
    # inode instead, so the running bash keeps reading the old, consistent
    # inode; install.sh re-execs itself after the patch phase to pick the
    # new code up. The target's mode is preserved on the new inode.
    import os
    import tempfile
    _dir = os.path.dirname(path) or "."
    _fd, _tmp = tempfile.mkstemp(dir=_dir, prefix=".hexciri-atomic-")
    try:
        with os.fdopen(_fd, "w") as _f:
            _f.write(text)
            _f.flush()
            os.fsync(_f.fileno())
        os.chmod(_tmp, os.stat(path).st_mode & 0o7777)
        os.replace(_tmp, path)
    except BaseException:
        try:
            os.unlink(_tmp)
        except OSError:
            pass
        raise


def _validate(text, where):
    if text.count(MARKER) != 1:
        _die('patch 96 marker occurs %d times in %s, want exactly 1' % (text.count(MARKER), where))
    if text.count(PLACE_ANCHOR) != 1:
        _die('icons-sync place calls occur %d times in %s, want exactly 1' % (text.count(PLACE_ANCHOR), where))
    if text.count(ENABLE_ANCHOR) != 1:
        _die('icons-sync user-block close occurs %d times in %s, want exactly 1' % (text.count(ENABLE_ANCHOR), where))
    if text.count(PLACEMENT_MARKER) != 1:
        _die('placement-step marker occurs %d times in %s, want exactly 1' % (text.count(PLACEMENT_MARKER), where))
    for needle in ('place_staged_user_file "etc/systemd/user/hexciri-clock-resync.service"',
                   'place_staged_user_file "etc/systemd/user/hexciri-clock-resync.timer"',
                   'systemctl --user enable --now hexciri-clock-resync.timer'):
        if needle not in text:
            _die('patched install.sh lacks %r (%s)' % (needle, where))


try:
    with open(installer) as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in repo, cannot extend the placement step" % installer)

if MARKER in raw:
    print("install.sh clock-resync timer enable already present, skipping")
else:
    if raw.count(PLACE_ANCHOR) != 1:
        _die('icons-sync place calls occur %d times, want exactly 1 (patch 79 placement step not applied?)' % raw.count(PLACE_ANCHOR))
    if raw.count(ENABLE_ANCHOR) != 1:
        _die('icons-sync user-block close occurs %d times, want exactly 1 (patch 79 placement step not applied?)' % raw.count(ENABLE_ANCHOR))
    raw = raw.replace(PLACE_ANCHOR, PLACE_NEW, 1)
    raw = raw.replace(ENABLE_ANCHOR, ENABLE_NEW, 1)
    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited install.sh on disk.
    _validate(raw, "edited text (not yet written)")
    _write_atomic(installer, raw)
    print("patched: install.sh placement step now places + enables the clock-resync timer (patch 96)")

# --- final on-disk validation: both insertions present exactly once, the section intact ---
with open(installer) as f:
    raw = f.read()
_validate(raw, "v2/install.sh on disk")
print("install.sh edit verified (clock-resync place calls + enable block present once, placement section intact)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. The edited installer must still parse ---
bash -n "$HEXCIRI_REPO_ROOT/v2/install.sh" || die "v2/install.sh fails bash -n after the clock-resync edit"

printf 'clock resync patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 96: stock clock gains resync(), placement step places + enables the clock-resync timer (PR #20255)"
