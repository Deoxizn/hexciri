#!/usr/bin/env bash
# Hexciri fork patch 171: carry browser profile locks over a hostname
# change (upstream #21634, commit d788fd3).
#
# What upstream does:
# - After omarchy-setup-hostname renames the machine, it re-points the
#   SingletonLock symlinks of Chromium-based browser profiles from the
#   old hostname to the new one. A Chromium-based browser refuses to
#   start on a profile whose SingletonLock, a symlink to <host>-<pid>,
#   names another host, so without this a rename breaks every browser
#   profile until the stale lock is removed by hand. Only locks naming
#   the old host are re-pointed; other hosts' locks and non-symlink
#   locks are left alone.
# - Test file skipped (no test/ dir in FORK_OUT).
#
# Fork adaptations:
# - None. The fork's hexciri-setup-hostname is the upstream file
#   renamed, and the tail (the hostnamectl call) is identical, so the
#   hunk ports as-is. The old/new hostname is read with uname -n
#   around the set-hostname call, exactly as upstream wrote it.
#
# Standalone: bash v2/patches/171-hostname-browser-locks.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "171-hostname-browser-locks.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "171-hostname-browser-locks.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. FORK_OUT edit ---
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 171 FORK_OUT edit failed"; }
import sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-setup-hostname",
     'done\n'
     '\n'
     'sudo hostnamectl set-hostname "$name"\n',
     'done\n'
     '\n'
     'old=$(uname -n)\n'
     'sudo hostnamectl set-hostname "$name"\n'
     'new=$(uname -n)\n'
     '\n'
     '# A Chromium-based browser refuses to start on a profile whose SingletonLock, a\n'
     '# symlink to <host>-<pid>, names another host, so the locks follow the rename.\n'
     'config="${XDG_CONFIG_HOME:-$HOME/.config}"\n'
     'for lock in "$config"/*/SingletonLock "$config"/*/*/SingletonLock; do\n'
     '  holder=$(readlink "$lock" 2>/dev/null) || continue\n'
     '  if [[ $holder =~ ^"$old"-([0-9]+)$ ]]; then\n'
     '    ln -sfn "$new-${BASH_REMATCH[1]}" "$lock" || true\n'
     '  fi\n'
     'done\n',
     "setup-hostname: re-point browser SingletonLock symlinks"),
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
print("hostname browser locks edits: %d applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
bash -n "$FORK_OUT/bin/hexciri-setup-hostname" || die "bash -n failed on hexciri-setup-hostname"
grep -q 'old=$(uname -n)' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the old-hostname capture"
grep -q 'new=$(uname -n)' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the new-hostname capture"
grep -q 'SingletonLock' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the SingletonLock loop"
grep -q 'BASH_REMATCH' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the pid carry-over"
grep -q 'sudo hostnamectl set-hostname "$name"' "$FORK_OUT/bin/hexciri-setup-hostname" || die "setup-hostname lost the set-hostname call"
printf 'hostname browser locks patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 171: carry browser profile locks over a hostname change (upstream #21634; SingletonLock re-point)"
