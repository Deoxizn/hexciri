#!/usr/bin/env bash
# Hexciri fork patch 178: repair icons clobbered by app updates.
#
# The report (2026-12-06, Devi, dokoz): Strata updated RC2 -> RC4 and its
# icon went unthemed in the bar and the launcher menu, and running a theme
# sync did nothing.
#
# Investigation:
#   * Strata did NOT change its icon. RC2 -> RC3 -> RC4 has zero changes
#     to the desktop entry, the icon name, the icon file, install.sh, or
#     Arch packaging (verified: desktop file byte-identical RC2 vs RC4,
#     io.github.lgse.Strata.svg md5 20f401d4d8bd18e27cfff43363fbe8ea at
#     both ends; RC3...RC4's only packaging change is the RPM spec).
#     Icon= is io.github.lgse.Strata throughout.
#   * What the RC update DOES do: Strata's install.sh
#     install_desktop_entry() runs `install -Dm644` over
#     ~/.local/share/icons/hicolor/scalable/apps/io.github.lgse.Strata.svg.
#     GNU install replaces a symlink destination with a real file (it does
#     NOT follow the link; verified by experiment), so it destroyed the
#     patch-103 shadow-link and put the brand SVG back. The themed render
#     at ~/.local/state/hexciri/current/icons/ is untouched.
#   * The icons sync repairs exactly this when it runs: a focused test of
#     the live ensure_hicolor_shadow_links (patches 48+49+103) on the
#     post-RC-update state re-links the entry, backs the RC4 file up to
#     .hexciri-bak.1, preserves the original backup, sets SHADOWED=1 /
#     LINKS_CHANGED=1 (revision bump, shell rescans), and is a no-op on a
#     second run. The sync logic is fine; the trigger is what failed.
#   * The trigger that should have fired is the icons-sync path unit: it
#     watches ~/.local/share/applications, and the Strata update reinstalls
#     the desktop file there. A live systemd test confirms PathChanged
#     fires on both `install -Dm644` overwrites and in-place edits. But
#     install.sh only enables the path unit when a unit file changed that
#     run (_USER_CHANGED=1), with no retry: a single failed enable leaves
#     it disabled forever. The clock-resync timer right below it does
#     retry (it enables whenever the timer is not already enabled).
#   * The theme step cannot cover it either: on a re-run with an unchanged
#     theme, theme-set is skipped (patch 166), and theme-set is what runs
#     the icons sync. So a routine update never runs the sync at all.
#   * Devi's "theme sync" was the themes.list sync, which never runs the
#     icons sync; the icons sync is `hexciri icons sync` or theme-set.
#
# What it does (two edits to v2/install.sh itself, patch-166 pattern):
#   1. Self-healing path-unit enable: restructure the _USER_CHANGED
#      block so the enable runs whenever the path unit is not already
#      enabled, not only when a unit file changed this run. The
#      daemon-reload still only runs on _USER_CHANGED. Mirrors the
#      clock-resync timer enable below it. Silent when already enabled.
#   2. Repair on re-run: after the theme step, on re-runs only, run
#      hexciri-icons-sync best-effort (guarded by -x, failure only warns).
#      This repairs the CURRENT clobbered state on the next update (the
#      path unit only fires on future desktop-file changes) and acts as a
#      safety net for any clobber the path unit misses. It is idempotent
#      (a no-op when nothing changed) and runs before the shell restart,
#      so the restarted shell picks up the repaired icons. Fresh installs
#      are untouched (theme-set already runs the sync there).
#
# This patch edits v2/install.sh itself (INSTALLER_DIR/install.sh).
# install.sh is the running script; the edit is written atomically
# (temp file in the same directory + rename, mode preserved) so the
# running bash keeps reading the old inode, and patch 105's re-exec
# then runs the patched copy once. The fold (same edits in the
# committed install.sh) is what makes it persist: patch 126's git_sync
# restore reverts install.sh to the committed version on every update,
# and patch 127's skip state means this patch does not re-run, so
# without the fold the fix would last exactly one update.
#
# Standalone: bash v2/patches/178-icons-sync-repair-on-update.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from the installer dir is warned
#   and skipped (partial sim trees); a present file whose anchor is
#   not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
#
# Sim: strata-icon-fix/sim/sim178.py replays this patch onto the real
# install.sh and checks: bash -n clean, idempotent second run, both
# edits land exactly once and nothing else changes, a drifted tree dies
# nonzero, and a bash harness with mock systemctl / hexciri-icons-sync
# proves the new behavior (path unit enabled when not already enabled,
# silent when already enabled, silent with no bus and nothing changed;
# icons sync runs on re-runs with the binary present, not on fresh
# installs, not when the binary is missing, and never fails the run).
# The shadow-link repair itself is proven separately by
# strata-icon-fix/sim/test-shadow-relink.sh against the live sync
# script (patches 48+49+103).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "178-icons-sync-repair-on-update.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }
CHANGED=0

# --- install.sh: self-healing icons-sync path enable + repair on re-run ---
step "Repairing icons clobbered by app updates (patch 178)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 178 install.sh edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]
rel = "install.sh"
path = os.path.join(install_dir, rel)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in installer dir, cannot repair icons clobbered by app updates" % rel)


def edit(label, old, new, marker):
    global s
    if marker in s and old not in s:
        print("%s: already present, skipping" % label)
        return False
    if s.count(old) != 1:
        _die("%s anchor not found exactly once in %s (count %d)" % (label, rel, s.count(old)))
    s = s.replace(old, new, 1)
    print("patched: %s" % label)
    return True


changed = []

# Edit 1 — self-healing path-unit enable. The old block only enabled
# when a unit file changed this run; a single failed enable left the
# unit disabled forever, so no app update ever triggered the sync.
OLD_ENABLE = """if [ "$_USER_CHANGED" = "1" ]; then
  if systemctl --user show-environment >/dev/null 2>&1; then
    systemctl --user daemon-reload 2>/dev/null && info "User systemd daemon-reloaded (session.slice + icons-sync units live)" || warn "user daemon-reload failed, session.slice + icons-sync units apply at the next login"
    systemctl --user enable --now hexciri-icons-sync.path 2>/dev/null && info "Enabled icons-sync path unit (icons sync on app install)" || warn "could not enable hexciri-icons-sync.path, run by hand: systemctl --user enable --now hexciri-icons-sync.path"
  else
    warn "no user systemd bus, icons-sync units installed but not enabled (run by hand after login: systemctl --user enable --now hexciri-icons-sync.path)"
  fi
fi
"""

NEW_ENABLE = """# Self-healing enable (patch 178): enable whenever the path unit is not
# already enabled, not only when a unit file changed this run. The path
# unit is what re-runs the icons sync when an app reinstalls its desktop
# entry; a single failed enable used to leave it disabled forever, so an
# app update that clobbered a hicolor shadow-link (Strata's RC installer
# overwrites the symlink with a real brand SVG on every update) was never
# repaired. Mirrors the clock-resync timer enable below.
if systemctl --user show-environment >/dev/null 2>&1; then
  if [ "$_USER_CHANGED" = "1" ]; then
    systemctl --user daemon-reload 2>/dev/null && info "User systemd daemon-reloaded (session.slice + icons-sync units live)" || warn "user daemon-reload failed, session.slice + icons-sync units apply at the next login"
  fi
  if [ "$_USER_CHANGED" = "1" ] || ! systemctl --user is-enabled --quiet hexciri-icons-sync.path 2>/dev/null; then
    systemctl --user enable --now hexciri-icons-sync.path 2>/dev/null && info "Enabled icons-sync path unit (icons sync on app install)" || warn "could not enable hexciri-icons-sync.path, run by hand: systemctl --user enable --now hexciri-icons-sync.path"
  fi
elif [ "$_USER_CHANGED" = "1" ]; then
  warn "no user systemd bus, icons-sync units installed but not enabled (run by hand after login: systemctl --user enable --now hexciri-icons-sync.path)"
fi
"""

changed.append(edit("install.sh icons-sync path enable is self-healing",
                    OLD_ENABLE, NEW_ENABLE,
                    "Self-healing enable (patch 178)"))

# Edit 2 — repair on re-run. The icons sync runs on theme-set, but on a
# re-run with an unchanged theme theme-set is skipped (patch 166), so a
# clobbered shadow-link is never repaired until the next theme change.
# Run the sync here on re-runs, after the theme step and before the
# shell restart. Idempotent and best-effort: never fails the install.
OLD_THEME_TAIL = """unset _theme_skip

# --- GTK settings + portal FileChooser (LocalSend file picker, 2026-11-23, fixed 2026-11-24) ---
"""

NEW_THEME_TAIL = """unset _theme_skip

# Patch 178: repair icons clobbered by app updates. The icons sync runs
# on theme-set, but on a re-run with an unchanged theme theme-set is
# skipped (patch 166), so an app update that overwrote a hicolor
# shadow-link (Strata's installer replaces the symlink with a real
# brand SVG on every update) is never repaired until the next theme
# change. Run the sync here on re-runs, after the theme step and
# before the shell restart: it is idempotent (a no-op when nothing
# changed) and best-effort, so it never fails the install.
if [ "${IS_RERUN:-0}" = "1" ] && [ -x "$HEXCIRI_PATH/bin/hexciri-icons-sync" ]; then
  "$HEXCIRI_PATH/bin/hexciri-icons-sync" 2>/dev/null || warn "hexciri-icons-sync failed, icons may be stale until the next theme change"
fi

# --- GTK settings + portal FileChooser (LocalSend file picker, 2026-11-23, fixed 2026-11-24) ---
"""

changed.append(edit("install.sh runs the icons sync on re-runs after the theme step",
                    OLD_THEME_TAIL, NEW_THEME_TAIL,
                    "Patch 178: repair icons clobbered by app updates"))

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, stat.S_IMODE(os.stat(path).st_mode))
    os.replace(tmp, path)
except OSError as e:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    _die("could not write %s atomically: %s" % (rel, e))
print("icons-sync repair patch: %d file edits applied" % sum(1 for c in changed if c))
PY
_PY_RC=$?
_PY_TEXT="$(cat "$_PY_OUT" 2>/dev/null)"
rm -f "$_PY_OUT"
printf '%s\n' "$_PY_TEXT" >&2
[ "$_PY_RC" = "0" ] || die "patch 178 install.sh edit failed"
case "$_PY_TEXT" in
  *patched:*) CHANGED=1 ;;
esac

# Syntax-check the edited installer.
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on patched install.sh"

info "  icons-sync repair: path unit enable is self-healing and the icons sync runs on re-runs after the theme step (patch 178)"

[ "$CHANGED" = "1" ] || info "  icons-sync repair: already present, skipping"
