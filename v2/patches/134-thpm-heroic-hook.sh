#!/usr/bin/env bash
# Hexciri fork patch 134: THPM Heroic symlink hook.
#
# The gap (2026-12-04, Devi): Heroic was not theme-treated (blue by
# default). THPM has a Heroic target (assets/templates/
# thpm-heroic.css.tpl renders to thpm-heroic.css, installed to
# ~/.config/heroic/themes/thpm.css), but Hexciri only enables THPM's
# steam integration, so THPM never renders the Heroic stylesheet on a
# theme switch. The Dorion (21) and Zed (22) hooks are the precedent
# for Hexciri-side theming when THPM does not cover an app; this hook
# is the Heroic equivalent.
#
# What it does, in three parts:
# 1. New hook file v2/hexciri-theme-hook-heroic.sh, deployed as
#    23-hexciri-heroic (after 20-hexciri-thpm, so the staged theme is
#    fresh). It symlinks the rendered thpm-heroic.css from the staged
#    theme (~/.local/state/hexciri/current/theme/, falling back to
#    the thpm-sync-bridged ~/.local/state/omarchy/current/theme/)
#    into Heroic's custom themes folder
#    (~/.config/heroic/themes/thpm.css). A symlink, not a copy, so it
#    always follows the current theme without re-copying. Skips
#    quietly when the source is missing or Heroic has never run (no
#    ~/.config/heroic); never dies, never fails the theme switch.
#    Heroic only loads the file once the custom theme folder is set
#    to ~/.config/heroic/themes/ and "thpm" is selected in Heroic
#    Settings > Accessibility > Custom Themes (one-time setup);
#    after that, switches apply (restart Heroic if it does not
#    hot-reload the file).
# 2. The installer enables THPM's heroic integration when Heroic is
#    installed (thpm enable heroic, next to thpm enable steam), so
#    THPM's reconcile writes thpm-heroic.css.tpl into the themed dir
#    and the renderer puts thpm-heroic.css into the staged theme.
#    Without this the hook's source never exists and it skips.
#    THPM's own heroic integration also writes a static copy to the
#    same destination; this hook runs after it (23 > 20) and replaces
#    that copy with the symlink, which is the final state.
# 3. The new hook file is added to patch_fingerprint()'s installer
#    tree list, so a hook change forces a re-install like the other
#    hooks.
#
# Standalone: bash v2/patches/134-thpm-heroic-hook.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A missing file or anchor dies loudly, so a real
#   upstream drift fails loud instead of shipping unpatched.
#
# Sim: parked-items-work/sim-134.py replays this patch onto the live
# install.sh + a mock repo and checks: bash -n clean on the hook and
# install.sh, idempotent second run, the hook deployed as 23, the
# fingerprint list includes it, the heroic enable block is present,
# and the hook itself symlinks a staged thpm-heroic.css into a mock
# Heroic themes dir, skips quietly when the source is missing or
# Heroic never ran, and leaves a non-THPM file alone.
#
# 2026-12-06 fix (in place): the 2b deployment-loop edit is idempotent
# now (patch 178 pattern). The old anchor assumed the list ends at zed
# and died with count 0 on a re-exec replay once patch 179 had inserted
# the splash hook after zed (Devi, 22:10 log: the update aborted at 134
# after the 179 fix forced a full replay). Corrected in place because a
# follow-up patch could not run: the update aborts at 134, so a patch
# numbered 182 would never be reached. Safe: the fixed 2b skips when the
# heroic entry is already in the loop and applies on a clean tree;
# sim134.py verifies both, plus the splash-without-heroic state.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "134-thpm-heroic-hook.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "134-thpm-heroic-hook.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. New hook file v2/hexciri-theme-hook-heroic.sh ---
step "Adding the Heroic theme hook (patch 134)"
_HOOK_DST="$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-heroic.sh"
_HOOK_MARKER="# Hexciri v2 theme hook 23: Heroic Games Launcher."
if [ -f "$_HOOK_DST" ] && grep -Fq "$_HOOK_MARKER" "$_HOOK_DST"; then
  printf 'v2/hexciri-theme-hook-heroic.sh: already present, skipping\n' >>"$_patch_log"
else
  cat >"$_HOOK_DST" <<'HOOK_EOF'
#!/usr/bin/env bash
# Hexciri v2 theme hook 23: Heroic Games Launcher.
# 2026-12-04, Devi: Heroic was not theme-treated (blue by default).
# THPM has a Heroic target (thpm-heroic.css.tpl renders to
# thpm-heroic.css), but Hexciri only enables THPM's steam integration,
# so THPM never renders the Heroic stylesheet on a theme switch. This
# hook is the Hexciri-side bridge (like Dorion 21): it symlinks the
# rendered thpm-heroic.css from the staged theme into Heroic's custom
# themes folder (~/.config/heroic/themes/thpm.css), so Heroic follows
# the theme. A symlink, not a copy, so it always follows the current
# theme without re-copying on every switch. The installer enables
# THPM's heroic integration when Heroic is installed (thpm enable
# heroic, next to thpm enable steam), so the template is rendered
# into the staged theme; without that the source is missing and this
# hook skips quietly.
# Runs after 20-hexciri-thpm, so the staged theme is fresh on every
# switch. Skips quietly when the source is missing or Heroic has never
# run (no ~/.config/heroic); never dies, never fails the theme switch.
# Heroic only loads the file once the custom theme folder is set to
# ~/.config/heroic/themes/ and "thpm" is selected in Heroic Settings >
# Accessibility > Custom Themes (one-time setup); after that, switches
# apply (restart Heroic if it does not hot-reload the file).
SRC_HEXCIRI="$HOME/.local/state/hexciri/current/theme/thpm-heroic.css"
SRC_OMARCHY="$HOME/.local/state/omarchy/current/theme/thpm-heroic.css"
DST_DIR="$HOME/.config/heroic/themes"
DST="$DST_DIR/thpm.css"
[ -d "$HOME/.config/heroic" ] || exit 0
SRC=""
[ -f "$SRC_HEXCIRI" ] && SRC="$SRC_HEXCIRI"
[ -z "$SRC" ] && [ -f "$SRC_OMARCHY" ] && SRC="$SRC_OMARCHY"
[ -n "$SRC" ] || exit 0
mkdir -p "$DST_DIR" 2>/dev/null || exit 0
ln -sfn "$SRC" "$DST" 2>/dev/null || exit 0
exit 0
HOOK_EOF
  chmod +x "$_HOOK_DST"
  printf 'patched: v2/hexciri-theme-hook-heroic.sh created (theme hook 23)\n' >>"$_patch_log"
  CHANGED=$((CHANGED + 1))
fi

# --- 2. install.sh: fingerprint list + deployment loop + heroic enable ---
step "Wiring the Heroic hook into install.sh (patch 134)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 134 install.sh edit failed"; }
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
    _die("%s not in installer dir, cannot wire the Heroic hook" % rel)

# 2a. Fingerprint list: add the hook file after the zed hook.
FP_OLD = '"$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-zed.sh" "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook.toml"'
FP_NEW = '"$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-zed.sh" "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-heroic.sh" "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook.toml"'
if "hexciri-theme-hook-heroic.sh" in s and FP_NEW in s:
    print("install.sh fingerprint list: already present, skipping")
elif s.count(FP_OLD) != 1:
    _die("fingerprint anchor not found exactly once in %s (count %d)" % (rel, s.count(FP_OLD)))
else:
    s = s.replace(FP_OLD, FP_NEW, 1)
    print("patched: install.sh fingerprint list includes the Heroic hook")

# 2b. Deployment loop: deploy as 23-hexciri-heroic after 22-hexciri-zed.
# Idempotent (patch 178 pattern): if the heroic entry is already in the
# deployment loop, skip. Anchor on the prefix up to and including zed
# (not the trailing '"; do"'): patch 179 inserts the splash hook right
# after zed, so the old anchor (zed followed by '"; do"') dies with
# count 0 on a re-exec replay once 179 has run -- the re-exec (patch
# 105) replays all patches onto the already-patched install.sh, and
# 179 runs after 134, so by the replay the line reads zed/splash/
# heroic. The old LOOP_NEW guard failed there too (splash sits between
# zed and heroic). Inserting after zed keeps the heroic hook deployed;
# its 23 prefix still runs it after thpm (20) and before splash (92).
LOOP_MARKER = '"hexciri-theme-hook-heroic.sh:23-hexciri-heroic"'
LOOP_PREFIX = 'for _hook in "hexciri-theme-hook-gtk.sh:10-hexciri-gtk" "hexciri-theme-hook-adapta.sh:11-hexciri-adapta" "hexciri-theme-hook-thpm-sync.sh:15-hexciri-thpm-sync" "hexciri-theme-hook-thpm.sh:20-hexciri-thpm" "hexciri-theme-hook-dorion.sh:21-hexciri-dorion" "hexciri-theme-hook-zed.sh:22-hexciri-zed"'
if LOOP_MARKER in s:
    print("install.sh deployment loop: already present, skipping")
elif s.count(LOOP_PREFIX) != 1:
    _die("deployment-loop anchor not found exactly once in %s (count %d)" % (rel, s.count(LOOP_PREFIX)))
else:
    s = s.replace(LOOP_PREFIX, LOOP_PREFIX + ' "hexciri-theme-hook-heroic.sh:23-hexciri-heroic"', 1)
    print("patched: install.sh deployment loop installs 23-hexciri-heroic")

# 2c. Enable THPM heroic next to steam, only when Heroic is installed.
STEAM_TAIL = '''  info "  THPM steam integration left disabled (enable with: thpm enable steam, once Steam is installed)"
fi'''
HEROIC_BLOCK = STEAM_TAIL + '''
# Enable THPM heroic here, not in the THPM step: the theme is applied
# by now, so THPM can render the Heroic stylesheet from the staged
# colors.toml (patch 134). Only when Heroic is installed; otherwise it
# stays disabled for `thpm enable heroic`. The 23-hexciri-heroic hook
# symlinks the rendered stylesheet into Heroic's themes folder on
# every switch after this.
if command -v thpm >/dev/null 2>&1 && command -v heroic >/dev/null 2>&1; then
  thpm enable heroic >/tmp/hexciri-thpm-heroic.log 2>&1 && info "  THPM heroic integration enabled (Heroic present)" || warn "  thpm enable heroic failed (see /tmp/hexciri-thpm-heroic.log), Heroic theming stays off until: thpm enable heroic"
elif command -v thpm >/dev/null 2>&1; then
  info "  THPM heroic integration left disabled (enable with: thpm enable heroic, once Heroic is installed)"
fi'''
if "thpm enable heroic" in s and HEROIC_BLOCK in s:
    print("install.sh heroic enable: already present, skipping")
elif s.count(STEAM_TAIL) != 1:
    _die("steam-enable anchor not found exactly once in %s (count %d)" % (rel, s.count(STEAM_TAIL)))
else:
    s = s.replace(STEAM_TAIL, HEROIC_BLOCK, 1)
    print("patched: install.sh enables THPM heroic when Heroic is installed")

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.134.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, stat.S_IMODE(os.stat(path).st_mode))
    os.replace(tmp, path)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
PY
cat "$_PY_OUT" >>"$_patch_log"
CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
rm -f "$_PY_OUT"

# --- Validation ---
bash -n "$_HOOK_DST" || die "bash -n failed on v2/hexciri-theme-hook-heroic.sh"
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 134 edit"
grep -Fq 'hexciri-theme-hook-heroic.sh:23-hexciri-heroic' "$INSTALLER_DIR/install.sh" || die "install.sh lost the 23-hexciri-heroic deployment"
grep -Fq '"$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-heroic.sh"' "$INSTALLER_DIR/install.sh" || die "install.sh fingerprint list lost the Heroic hook"
grep -Fq 'thpm enable heroic' "$INSTALLER_DIR/install.sh" || die "install.sh lost the thpm enable heroic step"
grep -Fq '# Hexciri v2 theme hook 23: Heroic Games Launcher.' "$_HOOK_DST" || die "hook file lost the patch 134 marker"

printf 'thpm-heroic-hook patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 134: Heroic theme hook 23 added (symlinks thpm-heroic.css into Heroic themes; thpm enable heroic when installed)"
