#!/usr/bin/env bash
# Hexciri fork patch 152: wake the display and lock screen when opening
# the laptop lid (upstream #21163, 8337222).
#
# What upstream does: with HandleLidSwitchExternalPower=ignore, closing the
# lid while plugged in locks and blanks the panel without suspending. On lid
# open Hyprland only ran omarchy-hyprland-monitor-clamshell, which skips DPMS
# enable outside docked clamshell mode and never wakes the lock service,
# leaving the display dark and fingerprint auth paused until a key press.
# Adds omarchy-system-lid-open, binds switch:off lid events to it (wake
# through a new omarchy-shell lock wake IPC method when locked, fall back to
# omarchy-system-wake when unlocked or if the shell is unreachable), re-checks
# omarchy-hw-laptop-closed once after 100ms, and preserves the longer resume
# blank window and fingerprint resume grace when waking right after suspend.
#
# Fork evaluation:
# - PORTED whole, renamed omarchy- -> hexciri-: the new lid-open bin, the
#   three utilities.lua switch:off binds, and the lock Service.qml rework
#   (armBlankTimer, runWake(delayMs), resume path via runWake, lock wake IPC).
# - SKIPPED: the omarchy-shell whitelist hunk. The `case "$1"$'\x1f'"$2"`
#   whitelist block (notifications/lock/...) does not exist in the fork: it
#   was added upstream after the pin, and the fork's hexciri-shell routes
#   `lock wake` through its generic qs ipc path, so lid-open falls back to
#   system-wake only when the shell is unreachable. No change needed.
#   Tests are skipped (no test/ dir in FORK_OUT).
#
# Standalone: bash v2/patches/152-lid-open.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "152-lid-open.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "152-lid-open.sh: $1" >&2; exit 1; }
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

step "Staging hexciri-system-lid-open (upstream #21163)"
install_new_file "bin/hexciri-system-lid-open" 755 <<'HEXCIRI_EOF_BIN_HEXCIRI_SYSTEM_LID_OPEN'
#!/bin/bash

# omarchy:summary=Reconcile displays and wake the screen when the laptop lid opens
# omarchy:group=system
# omarchy:hidden=true

# On non-ACPI laptops, hexciri-hw-laptop-closed queries logind, which reads the
# switch independently of Hyprland and can briefly lag behind switch:off.
# Re-check once before treating the lid as closed.
lid_closed() {
  hexciri-hw-laptop-closed && sleep 0.1 && hexciri-hw-laptop-closed
}

# Hyprland can replay a switch binding while the lid is still closed, and a
# closed lid must never light the panel. When open and locked, wake through the
# lock service (which runs hexciri-system-wake, resumes fingerprint auth, and
# re-arms the blank timer); fall back to hexciri-system-wake when unlocked or
# if the shell cannot answer. Both wake paths reconcile clamshell state.
if lid_closed; then
  hexciri-hyprland-monitor-clamshell
elif ! wake_reply=$(hexciri-shell lock wake 2>/dev/null) || [[ $wake_reply != "ok" ]]; then
  hexciri-system-wake >/dev/null 2>&1 || true
fi
HEXCIRI_EOF_BIN_HEXCIRI_SYSTEM_LID_OPEN

step "Porting upstream edits (lid-open)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 152 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('default/hypr/bindings/utilities.lua',
     'o.bind("switch:off:Lid Switch", nil, "hexciri-hyprland-monitor-clamshell", { locked = true })', 'o.bind("switch:off:Lid Switch", nil, "hexciri-system-lid-open", { locked = true })',
     'utilities.lua: Lid Switch open wakes via lid-open'),
    ('default/hypr/bindings/utilities.lua',
     'o.bind("switch:off:Apple SMC power/lid events", nil, "hexciri-hyprland-monitor-clamshell", { locked = true })', 'o.bind("switch:off:Apple SMC power/lid events", nil, "hexciri-system-lid-open", { locked = true })',
     'utilities.lua: Apple SMC lid open wakes via lid-open'),
    ('default/hypr/bindings/utilities.lua',
     'o.bind("switch:off:cros_ec_buttons", nil, "hexciri-hyprland-monitor-clamshell", { locked = true })', 'o.bind("switch:off:cros_ec_buttons", nil, "hexciri-system-lid-open", { locked = true })',
     'utilities.lua: cros_ec lid open wakes via lid-open'),
    ('shell/plugins/lock/Service.qml',
     '  function armBlankTimer(delayMs) {\n    idleBlankTimer.interval = delayMs || idleBlankTimer.idleMs\n    idleBlankTimer.armedAt = Date.now()\n    idleBlankTimer.restart()\n  }', '  function armBlankTimer(delayMs) {\n    var now = Date.now()\n    var targetMs = delayMs || idleBlankTimer.idleMs\n    if (idleBlankTimer.running && idleBlankTimer.armedAt > 0) {\n      var elapsedMs = now - idleBlankTimer.armedAt\n      if (elapsedMs > idleBlankTimer.interval + 2000) targetMs = Math.max(targetMs, idleBlankTimer.resumeMs)\n      else if (elapsedMs >= 0 && idleBlankTimer.interval - elapsedMs > targetMs) return\n    }\n    idleBlankTimer.interval = targetMs\n    idleBlankTimer.armedAt = now\n    idleBlankTimer.restart()\n  }',
     'lock Service: armBlankTimer preserves a longer remaining resume window'),
    ('shell/plugins/lock/Service.qml',
     '  function runWake() {\n    if (!wakeProcess.running) wakeProcess.running = true\n    if (lockRequested) armBlankTimer()\n    resumeFingerprint()\n    nudgeFingerprint()\n  }', '  function runWake(delayMs) {\n    if (lockRequested && fingerprintPaused && fingerprintResumeTimer.running\n        && FingerprintModel.spannedSleep(Date.now() - fingerprintResumeTimer.lastTickMs, fingerprintResumeTimer.interval)) {\n      fingerprintResumeTimer.stop()\n      fingerprintSleptWhilePaused = true\n      delayMs = Math.max(delayMs || 0, idleBlankTimer.resumeMs)\n    }\n    if (!wakeProcess.running) wakeProcess.running = true\n    if (lockRequested) armBlankTimer(delayMs)\n    resumeFingerprint()\n    nudgeFingerprint()\n  }',
     'lock Service: runWake takes a delay and applies the resume grace'),
    ('shell/plugins/lock/Service.qml',
     '        // A panel blanked before the sleep stays dark through the resume, and\n        // opening the lid is no input that would light it.\n        if (!wakeProcess.running) wakeProcess.running = true\n        root.resumeFingerprint()\n        root.armBlankTimer(idleBlankTimer.resumeMs)', '        // A panel blanked before the sleep stays dark through the resume, and\n        // opening the lid is no input that would light it.\n        root.runWake(idleBlankTimer.resumeMs)',
     'lock Service: resume path wakes through runWake'),
    ('shell/plugins/lock/Service.qml',
     '    function isLocked(): string {\n      return root.currentlyLocked() ? "true" : "false"\n    }\n\n    function status(): string {', '    function isLocked(): string {\n      return root.currentlyLocked() ? "true" : "false"\n    }\n\n    function wake(): string {\n      if (!root.currentlyLocked()) return "unlocked"\n      root.runWake()\n      return "ok"\n    }\n\n    function status(): string {',
     'lock Service: lock wake IPC'),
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
print("patch 152: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q 'hexciri-system-lid-open' "$FORK_OUT/default/hypr/bindings/utilities.lua" || die "utilities.lua lost the lid-open binds"
if grep -q 'hexciri-hyprland-monitor-clamshell' "$FORK_OUT/default/hypr/bindings/utilities.lua"; then
  die "utilities.lua still binds lid-open to monitor-clamshell"
fi
grep -q 'function wake()' "$FORK_OUT/shell/plugins/lock/Service.qml" || die "lock Service.qml lost the wake IPC"
grep -q 'function runWake(delayMs)' "$FORK_OUT/shell/plugins/lock/Service.qml" || die "lock Service.qml lost runWake(delayMs)"
bash -n "$FORK_OUT/bin/hexciri-system-lid-open" || die "hexciri-system-lid-open fails bash -n"
printf 'lid-open patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 152: lid-open wake+lock (new bin, lock wake IPC; shell whitelist hunk skipped, no fork target)"
