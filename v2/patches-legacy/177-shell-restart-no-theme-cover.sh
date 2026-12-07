#!/usr/bin/env bash
# Hexciri fork patch 177: no theme-color flash on a plain shell restart.
#
# Devi: on every `hexciri update`, the "theme installed popup" appears
# again, at the end of the Hexciri section, not during the theme step.
#
# Investigation (2026-12-05/06):
#   * The theme step does NOT run theme-set on update. Patch 166
#     evaluates the skip before the step header, and the Dec 4 21:17
#     update log shows it firing for aqua-daydream ("Theme already
#     applied: aqua-daydream (staged files match, skipping re-apply)").
#     install.sh invokes hexciri-theme-set nowhere else, and
#     hexciri-theme-ensure / hexciri-theme-sync never run during update.
#   * No intro video exists for the current theme, so neither intro
#     mechanism can fire: aqua-daydream ships 6 JPG backgrounds and no
#     intros/ directory, the fork installs no omarchy-themes-intros
#     package, and the theme-change cover in hexciri-theme-set only
#     sets THEME_BACKGROUND_COVER when an intro clip resolves or
#     `owe status .intro` is true. The boot intro in
#     hexciri-theme-bg-boot-intro is marker-gated per Hyprland session
#     and also needs a clip to play.
#   * What DOES fire on every update is the shell restart in the
#     update driver's services-only phase (hexciri-update-restart),
#     which runs seconds after the Hexciri section ends (the keyring /
#     system-packages / orphan sections between them are instant
#     no-ops when up to date). On every shell start, BackgroundIntro
#     maps the covers panel: a fullscreen Rectangle in
#     Commons.Color.background (the theme's background color) with the
#     current wallpaper image on top of it. The wallpaper image decodes
#     asynchronously, so until it lands the panel is a solid block of
#     the theme color; for a light theme like aqua-daydream that reads
#     as a bright fullscreen "theme installed" flash on every update.
#     On a restart the live desktop already shows the same wallpaper
#     underneath (OWE keeps running across a shell restart), so the
#     solid color buys nothing: it only hides the half-loaded shell,
#     which the wallpaper image alone already does.
#
# What it does:
#   * shell/services/BackgroundIntro.qml, covers panel Rectangle:
#     visible: root.cover
#     -> visible: root.cover && (root.startupPending || root.themeToken !== "")
#     The solid theme color now paints only when a cover is actually
#     doing theme work: a fresh login (startupPending, the black
#     startup cover's companion) or a real theme/background change
#     (themeToken set by prepareTheme). A plain shell restart
#     (session consumed, no themeToken) shows only the wallpaper image
#     over the live desktop, no bright flash.
#   * Login intro and real theme-install/set covers are untouched:
#     startupPending is true on a new login, themeToken is set for
#     every prepareTheme/playThemeIntro path, so both still paint the
#     color. The 10s fallback timer and finishStartup still clear the
#     cover as before.
#
# Standalone: bash v2/patches/177-shell-restart-no-theme-cover.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: theme-popup-fix/sim/sim177.py builds a minimal FORK_OUT with the
#   post-120 BackgroundIntro.qml covers Rectangle, runs this patch twice
#   (apply + no-op re-run), and checks the changed line, that a drifted
#   tree dies nonzero, and that the login (startupPending) and theme
#   change (themeToken) conditions still select the rectangle. No QML
#   toolchain on the VM, so byte-identity with the intended post-patch
#   line is the check (same as patches 115/116/117/118/120/175/176).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "177-shell-restart-no-theme-cover.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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

step "No theme-color flash on a plain shell restart (BackgroundIntro.qml)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 177 BackgroundIntro edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/services/BackgroundIntro.qml"

# The covers panel Rectangle: solid theme background color behind the
# outgoing wallpaper image. On a plain shell restart it is a bright
# fullscreen flash while the image decodes; the live desktop already
# shows the same wallpaper underneath, so the color buys nothing there.
# Keep it for a fresh login (startupPending) and for a real theme or
# background change (themeToken set by prepareTheme); hide it otherwise.
OLD = """      Rectangle {
        anchors.fill: parent
        visible: root.cover
        color: Commons.Color.background
      }
"""

NEW = """      Rectangle {
        anchors.fill: parent
        visible: root.cover && (root.startupPending || root.themeToken !== "")
        color: Commons.Color.background
      }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".no-theme-cover.177.", suffix=".tmp")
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

if NEW in raw:
    if raw.count(NEW) != 1:
        _die("%s: new block occurs %d times, want exactly 1" % (target, raw.count(NEW)))
    print("shell/services/BackgroundIntro.qml already present, skipping")
    sys.exit(0)
if raw.count(OLD) != 1:
    _die("%s: anchor occurs %d times, want exactly 1" % (target, raw.count(OLD)))
out = raw.replace(OLD, NEW, 1)
_atomic_write(target, out)
_m = 'visible: root.cover && (root.startupPending || root.themeToken !== "")'
if out.count(_m) != 1:
    _die(target + ": validation marker occurs %d times after edit, want exactly 1" % out.count(_m))
print("patched: BackgroundIntro.qml no theme-color flash on plain shell restart")
PY
cat "$_PY_OUT" >>"$_patch_log"
rm -f "$_PY_OUT"
