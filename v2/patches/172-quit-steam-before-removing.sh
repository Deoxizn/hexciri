#!/usr/bin/env bash
# Hexciri fork patch 172: quit Steam before removing it
# (upstream #21309, commit b918a78).
#
# What upstream does:
# - After the pre-remove lifecycle hook, quit a running Steam (and its
#   steamwebhelper) before dropping the package and removing its data:
#   closing Steam's window leaves it running in the tray, where it
#   would keep running and write data back after the rm. SIGTERM, wait
#   up to 10s, then SIGKILL if it is still there.
# - The rm -rf block becomes an XDG-aware steam_dirs array: the four
#   default locations plus $XDG_DATA_HOME/Steam, $XDG_CONFIG_HOME/steam
#   and $XDG_CACHE_HOME/steam when those are absolute, in case XDG
#   settings changed after Steam was installed.
# - Test file skipped (no test/ dir in FORK_OUT).
#
# Fork adaptations:
# - The quit block is inserted after the fork's guarded lifecycle line
#   (`command -v hexciri-lifecycle-dispatch ... || true`), not after
#   upstream's bare `omarchy-lifecycle-dispatch pre-remove steam`: the
#   fork has no `echo "Removing Steam..."` line and guards the dispatch
#   call. The rm -rf block is identical in the fork, so that hunk
#   ports as-is.
# - No omarchy references in either new block (both are generic).
#
# Standalone: bash v2/patches/172-quit-steam-before-removing.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "172-quit-steam-before-removing.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "172-quit-steam-before-removing.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. FORK_OUT edit ---
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 172 FORK_OUT edit failed"; }
import sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-remove-gaming-steam",
     'command -v hexciri-lifecycle-dispatch >/dev/null 2>&1 && hexciri-lifecycle-dispatch pre-remove steam || true\n'
     'hexciri-pkg-drop steam\n',
     'command -v hexciri-lifecycle-dispatch >/dev/null 2>&1 && hexciri-lifecycle-dispatch pre-remove steam || true\n'
     '\n'
     '# Closing its window leaves Steam running in the tray, where it would keep\n'
     '# running and write data back after the rm.\n'
     'uid=$(id -u)\n'
     "steam_procs='steam|steamwebhelper'\n"
     'if pgrep -u "$uid" -x "$steam_procs" >/dev/null; then\n'
     '  pkill -u "$uid" -x "$steam_procs" || true\n'
     '  for ((i = 0; i < 50; i++)); do\n'
     '    pgrep -u "$uid" -x "$steam_procs" >/dev/null || break\n'
     '    sleep 0.2\n'
     '  done\n'
     '  if pgrep -u "$uid" -x "$steam_procs" >/dev/null; then\n'
     '    pkill -KILL -u "$uid" -x "$steam_procs" || true\n'
     '  fi\n'
     'fi\n'
     '\n'
     'hexciri-pkg-drop steam\n',
     "remove-gaming-steam: quit running Steam first"),
    ("bin/hexciri-remove-gaming-steam",
     'rm -rf \\\n'
     '  "$HOME/.steam" \\\n'
     '  "$HOME/.local/share/Steam" \\\n'
     '  "$HOME/.config/steam" \\\n'
     '  "$HOME/.cache/steam"\n',
     '# Keep the default locations in case XDG settings changed after Steam was installed.\n'
     'steam_dirs=("$HOME/.steam" "$HOME/.local/share/Steam" "$HOME/.config/steam" "$HOME/.cache/steam")\n'
     '[[ ${XDG_DATA_HOME:-} == /* ]] && steam_dirs+=("$XDG_DATA_HOME/Steam")\n'
     '[[ ${XDG_CONFIG_HOME:-} == /* ]] && steam_dirs+=("$XDG_CONFIG_HOME/steam")\n'
     '[[ ${XDG_CACHE_HOME:-} == /* ]] && steam_dirs+=("$XDG_CACHE_HOME/steam")\n'
     'rm -rf -- "${steam_dirs[@]}"\n',
     "remove-gaming-steam: XDG-aware Steam dirs"),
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

for label in changed:
    print("patched: %s" % label)
print("quit Steam before removing edits: %d applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
bash -n "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "bash -n failed on hexciri-remove-gaming-steam"
grep -q "steam_procs='steam|steamwebhelper'" "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the Steam process list"
grep -q 'pkill -KILL' "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the SIGKILL fallback"
grep -q 'steam_dirs=' "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the XDG-aware dirs"
grep -q 'XDG_DATA_HOME/Steam' "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the XDG_DATA_HOME dir"
grep -q 'hexciri-pkg-drop steam' "$FORK_OUT/bin/hexciri-remove-gaming-steam" || die "remove-gaming-steam lost the pkg-drop call"
if grep -q 'rm -rf \\' "$FORK_OUT/bin/hexciri-remove-gaming-steam"; then
  die "remove-gaming-steam still has the old rm -rf block"
fi
printf 'quit Steam before removing patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 172: quit Steam before removing it (upstream #21309; SIGTERM then SIGKILL, XDG-aware dirs)"
