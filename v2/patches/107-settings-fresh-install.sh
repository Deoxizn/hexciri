#!/usr/bin/env bash
# Hexciri fork patch 107: fresh installs never install Hexciri Settings
# (pizza.dirty.settings).
#
# Root cause (proven in sim 2026-12-03, real upstream plugin scripts,
# no shell running): the Settings install step in v2/install.sh tries
# `hexciri plugin add <url> --enable --yes` first. plugin add clones +
# validates + moves the plugin into place, THEN calls `hexciri-shell
# shell rescanPlugins`. With no shell running (fresh bootstrap from a
# tty, no compositor, no Wayland socket) that IPC call fails with
# "hexciri-shell is not running", and plugin add runs under
# `set -euo pipefail`, so it exits 1 AFTER the move: the checkout is
# already in ~/.config/hexciri/plugins/pizza.dirty.settings and valid.
# install.sh treated that as total failure and ran the fallback
# `git clone` into the same path, which fails because git refuses a
# non-empty target ("destination path already exists and is not an
# empty directory", exit 128), and the fallback's else branch then
# `rm -rf`'d the good checkout. Net result on every fresh install: no
# plugin dir, no launcher entry, no built app, only a warn line lost
# in the install output. `hexciri update` on the same machine installs
# it fine, because the shell IS running there, so rescanPlugins
# succeeds: the gap is fresh-install-only, not a missing step.
#
# Fix (this patch, install.sh only): when plugin add fails, first
# check whether it already moved a valid checkout into place (manifest
# present + hexciri-plugin-validate passes) and keep it, proceeding to
# the synchronous build below. Only when nothing valid is there, remove
# any invalid leftover and clone fresh. Genuine failures (no network,
# bad repo) still warn and continue, and the next hexciri update
# retries, as the step's design intends.
#
# The build below the step is untouched: once the plugin dir lands, the
# synchronous `plugin/install --quiet` build runs exactly as before.
#
# Standalone: bash v2/patches/107-settings-fresh-install.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A missing anchor dies loudly.
#
# Patch 107 touches no fork files: its edit targets v2/install.sh in
# the repo tree only. FORK_OUT is required by the patch contract only
# and is never read here. The install.sh write is atomic (patch 105):
# temp file in the same dir + fsync + os.replace, mode preserved.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "107-settings-fresh-install.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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

# --- 1. Settings step: keep plugin-add's moved checkout ---
step "Patch 107: fresh installs keep the Settings plugin checkout"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 107 install.sh edit failed"; }
import sys

installer_dir = sys.argv[1]
installer = installer_dir + "/install.sh"

def _write_atomic(path, text):
    # Patch 105: atomic write (temp file in the same dir + os.replace).
    # A truncate-and-rewrite of v2/install.sh while bash is executing it
    # invalidates bash's file offset and crashes the running installer.
    # os.replace swaps the inode instead, so the running bash keeps
    # reading the old, consistent inode; install.sh re-execs itself
    # after the patch phase to pick the new code up. The target's mode
    # is preserved on the new inode.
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

OLD_BLOCK = '''elif ! "$_HEXCIRI_CLI" plugin add "$SETTINGS_PLUGIN_URL" --enable --yes >/dev/null 2>&1; then
  # No shell running (bootstrap from tty3): plugin add needs the shell
  # for rescan/enable, so clone + validate directly and let the first
  # shell start load Service.qml. Never die the install over this.
  mkdir -p "$HOME/.config/hexciri/plugins"
  if git clone -- "$SETTINGS_PLUGIN_URL" "$SETTINGS_PLUGIN_DIR" 2>/dev/null && "$_HEXCIRI_VALIDATE" "$SETTINGS_PLUGIN_DIR" >/dev/null 2>&1; then
    info "  settings plugin cloned (shell not running, enable happens on first shell start): $SETTINGS_PLUGIN_DIR"
  else
    rm -rf "$SETTINGS_PLUGIN_DIR"
    warn "  Hexciri Settings plugin could not be installed (network or git), app not built; the next hexciri update retries it"
  fi
else
  info "  settings plugin installed + enabled: $SETTINGS_PLUGIN_ID"
fi'''

NEW_BLOCK = '''elif ! "$_HEXCIRI_CLI" plugin add "$SETTINGS_PLUGIN_URL" --enable --yes >/dev/null 2>&1; then
  # Patch 107: plugin add clones + validates + moves the plugin into
  # place, then calls hexciri-shell rescanPlugins. With no shell running
  # (fresh bootstrap from a tty) that IPC call fails and plugin add
  # exits non-zero AFTER the move, so the checkout is already here and
  # valid. Keep it instead of re-cloning into the occupied dir: git
  # clone refuses a non-empty target, and the old fallback then rm -rf'd
  # the good checkout, leaving no plugin at all. Only clone fresh when
  # nothing valid is here. Never die the install over this.
  if [ -f "$SETTINGS_PLUGIN_DIR/manifest.json" ] && "$_HEXCIRI_VALIDATE" "$SETTINGS_PLUGIN_DIR" >/dev/null 2>&1; then
    info "  settings plugin installed (shell not running, enable happens on first shell start): $SETTINGS_PLUGIN_DIR"
  else
    rm -rf "$SETTINGS_PLUGIN_DIR"
    mkdir -p "$HOME/.config/hexciri/plugins"
    if git clone -- "$SETTINGS_PLUGIN_URL" "$SETTINGS_PLUGIN_DIR" 2>/dev/null && "$_HEXCIRI_VALIDATE" "$SETTINGS_PLUGIN_DIR" >/dev/null 2>&1; then
      info "  settings plugin cloned (shell not running, enable happens on first shell start): $SETTINGS_PLUGIN_DIR"
    else
      rm -rf "$SETTINGS_PLUGIN_DIR"
      warn "  Hexciri Settings plugin could not be installed (network or git), app not built; the next hexciri update retries it"
    fi
  fi
else
  info "  settings plugin installed + enabled: $SETTINGS_PLUGIN_ID"
fi'''

NEW_MARKER = "# Patch 107: plugin add clones + validates"

with open(installer) as _f:
    raw = _f.read()

if NEW_MARKER in raw:
    if OLD_BLOCK in raw:
        raise SystemExit("patch 107: new marker present but old block still present, refusing to guess")
    print("already present, skipping")
else:
    if raw.count(OLD_BLOCK) != 1:
        raise SystemExit("patch 107: settings fallback block occurs %d times, want exactly 1" % raw.count(OLD_BLOCK))
    raw = raw.replace(OLD_BLOCK, NEW_BLOCK, 1)
    if raw.count(NEW_MARKER) != 1:
        raise SystemExit("patch 107: new marker occurs %d times after edit, want exactly 1" % raw.count(NEW_MARKER))
    _write_atomic(installer, raw)
    print("patched: settings fallback keeps plugin-add checkout")
PY
rm -f "$_PY_OUT"
info "Patch 107: fresh installs keep the Settings plugin checkout"
