#!/usr/bin/env bash
# Hexciri fork patch 111: keep the update's shell-restart step quiet.
#
# The update's "Restarting shell" step prints two lines on the terminal
# that Devi asked to remove (2026-12-03, dokoz log):
#   Hyprland config reloaded (hyprctl reload)
#   GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu
# Both come from bin/hexciri-update-restart, added by patch 08 (sections
# 8d and 8f), NOT from the controller: the restart bin is invoked by
# hexciri-update's restart step, so its echoes bypass install.sh's
# compact-output routing (which only covers install.sh's own step/info
# lines) and print straight to the terminal.
#
# Fix: gate both success echoes on HEXCIRI_VERBOSE (the compact-output
# verbose switch: `HEXCIRI_VERBOSE=1 hexciri update` shows them again).
# The reload and the shortcut registration still run exactly as before;
# only the terminal lines go away. The failure line ("GlobalShortcuts
# still missing after shell restart ...") stays unconditional: it is a
# real problem, not noise, and Devi would want to see it.
#
# The two strings stay in the file, so install.sh's placement
# verification (grep for 'Hyprland config reloaded (hyprctl reload)' and
# 'GlobalShortcuts registered' in the installed hexciri-update-restart)
# still passes. No install.sh edit needed.
#
# Standalone: bash v2/patches/111-restart-quiet.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "111-restart-quiet.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "111-restart-quiet.sh: $1" >&2; exit 1; }
CHANGED=0

# --- Gate the two restart success lines on HEXCIRI_VERBOSE ---
step "Quieting the shell-restart success lines in hexciri-update-restart (patch 111)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 111 restart edit failed"; }
import sys

root = sys.argv[1]
rel = "bin/hexciri-update-restart"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(root + "/" + rel, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot quiet the restart lines" % rel)


def _edit(anchor, new, what):
    global s
    if new in s:
        print("%s already present, skipping" % what)
        return 0
    if s.count(anchor) != 1:
        _die('%s anchor occurs %d times, want exactly 1' % (what, s.count(anchor)))
    s = s.replace(anchor, new, 1)
    if s.count(new) != 1:
        _die('%s occurs %d times after the edit, want exactly 1' % (what, s.count(new)))
    print("patched: %s" % what)
    return 1


# Edit 1 (patch 08 section 8d): the Hyprland reload line. The reload
# itself is unchanged; only the echo is gated on verbose. The string
# stays in the file so install.sh's placement verification keeps passing.
edits = 0
edits += _edit(
    '    hexciri-restart-hyprctl && echo "Hyprland config reloaded (hyprctl reload)"\n',
    '    hexciri-restart-hyprctl && [[ ${HEXCIRI_VERBOSE:-0} == "1" ]] && echo "Hyprland config reloaded (hyprctl reload)"\n',
    "hyprctl reload line",
)

# Edit 2 (patch 08 section 8f): the GlobalShortcuts success line. Only
# the success echo is gated; the failure echo ("GlobalShortcuts still
# missing ...") stays unconditional, it is a real problem. The string
# stays in the file so install.sh's placement verification keeps passing.
edits += _edit(
    '    if [[ $_gs_ok == "1" ]]; then echo "GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu"; else echo "GlobalShortcuts still missing after shell restart (omarchy:menu.root / omarchy:ipc.hexciri.dock.apps; run: hexciri-restart-shell)"; fi\n',
    '    if [[ $_gs_ok == "1" ]]; then [[ ${HEXCIRI_VERBOSE:-0} == "1" ]] && echo "GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu"; else echo "GlobalShortcuts still missing after shell restart (omarchy:menu.root / omarchy:ipc.hexciri.dock.apps; run: hexciri-restart-shell)"; fi\n',
    "GlobalShortcuts registered line",
)

with open(root + "/" + rel, "w", encoding="utf-8") as f:
    f.write(s)
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched restart file must still parse, reload + poll intact ---
bash -n "$FORK_OUT/bin/hexciri-update-restart" || die "bin/hexciri-update-restart fails bash -n after the quiet edit"
grep -q 'Hyprland config reloaded (hyprctl reload)' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the Hyprland reload line (placement verification would die)"
grep -q 'GlobalShortcuts registered' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the GlobalShortcuts line (placement verification would die)"
[ "$(grep -c 'Hyprland config reloaded (hyprctl reload)' "$FORK_OUT/bin/hexciri-update-restart")" = "1" ] || die "Hyprland reload line occurs more than once"
[ "$(grep -c 'GlobalShortcuts registered' "$FORK_OUT/bin/hexciri-update-restart")" = "1" ] || die "GlobalShortcuts line occurs more than once"
grep -q 'hexciri-restart-hyprctl && \[\[ ${HEXCIRI_VERBOSE:-0} == "1" \]\] && echo "Hyprland config reloaded (hyprctl reload)"' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the verbose gate on the reload line"
grep -q 'then \[\[ ${HEXCIRI_VERBOSE:-0} == "1" \]\] && echo "GlobalShortcuts registered: Super+Space apps / Super+Alt+Space menu"; else echo "GlobalShortcuts still missing' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the verbose gate on the GlobalShortcuts line"
grep -q 'hyprctl globalshortcuts' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the GlobalShortcuts poll"
grep -q 'hexciri-restart-shell || true' "$FORK_OUT/bin/hexciri-update-restart" || die "restart lost the shell restart"
[ -x "$FORK_OUT/bin/hexciri-update-restart" ] || die "bin/hexciri-update-restart is not executable"

printf 'restart quiet patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 111: shell-restart success lines gated on HEXCIRI_VERBOSE (terminal stays quiet, reload + shortcuts still run)"
