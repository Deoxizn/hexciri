#!/usr/bin/env bash
# Hexciri fork patch 176: bang searches open in the default browser
# (xdg-open) instead of hexciri-launch-browser.
#
# Patch 175 wired bangs to Util.execArgv(["hexciri-launch-browser", ...]).
# hexciri-launch-browser is the renamed upstream omarchy-launch-browser:
# it resolves the default browser via mimeapps.list, so on Hexciri it
# opens Brave Origin. But the launcher NAME is Hexciri-specific: stock
# Omarchy has omarchy-launch-browser, not hexciri-launch-browser, so the
# feature as written does not work on stock Omarchy at all. xdg-open
# exists on both, respects the system default browser (Hexciri: Brave
# Origin; stock Omarchy: Chrome), and hands the URL to a running browser
# instance as a new tab via the standard desktop-file handling, which
# preserves the tab behavior the in-flight new-tab fix is about.
#
# What it does:
#   * shell/plugins/dock/AppGrid.qml openBang(): hexciri-launch-browser
#     -> xdg-open. One line; the menu side (Deoxizn/nyxiri-menu Menu.qml)
#     makes the same one-line change in its own repo.
#   * No Bangs.js change: that file only builds URLs, it never launches
#     anything, and the two copies (menu + dock) stay byte-identical.
#
# Standalone: bash v2/patches/176-default-browser-bangs.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: bangs-default-browser-work/sim/sim176.py builds a minimal FORK_OUT
#   with the post-175 AppGrid.qml openBang block, runs this patch twice
#   (apply + no-op re-run), and checks the changed line and that a
#   drifted tree dies nonzero. No QML toolchain on the VM, so
#   byte-identity with the intended post-patch line is the check (same
#   as patches 115/116/117/118/120/175).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "176-default-browser-bangs.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "176-default-browser-bangs.sh: $1" >&2; exit 1; }
CHANGED=0

# --- AppGrid.qml: openBang launches with xdg-open, not hexciri-launch-browser ---
step "Pointing dock bang searches at the default browser (xdg-open)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 176 AppGrid edit failed"; }
import os
import stat
import sys
import tempfile

root = sys.argv[1]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".default-browser-bangs.176.", suffix=".tmp")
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


# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # AppGrid.qml openBang(): xdg-open exists on stock Omarchy and
    # Hexciri alike and respects the system default browser, where
    # hexciri-launch-browser is a Hexciri-only name (stock Omarchy has
    # omarchy-launch-browser instead). The menu side makes the same
    # one-line change in Deoxizn/nyxiri-menu Menu.qml.
    ("shell/plugins/dock/AppGrid.qml",
     "    Util.execArgv([\"hexciri-launch-browser\", b.url])\n",
     "    Util.execArgv([\"xdg-open\", b.url])\n",
     "AppGrid openBang uses xdg-open"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot apply (%s)" % (rel, label))
    if new in s:
        if s.count(new) != 1:
            _die("%s: new line occurs %d times, want exactly 1 (%s)" % (rel, s.count(new), label))
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (rel, s.count(old), label))
    s = s.replace(old, new, 1)
    _atomic_write(fp, s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("dock AppGrid patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'default-browser bangs patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 176: bang searches open in the default browser (xdg-open), not hexciri-launch-browser"
