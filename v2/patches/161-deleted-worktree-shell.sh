#!/usr/bin/env bash
# Hexciri fork patch 161: stop a deleted worktree's shell on restart
# (upstream #20895, 32bc11c).
#
# What upstream does: a worktree removed while its shell still ran left
# nothing on disk to recognise, and quickshell kill -p refuses a missing
# config, so the stray survived every restart. Recognise it by its own
# OMARCHY_PATH and kill other trees' shells by pid.
#
# Fork evaluation:
# - PORTED whole, renamed: omarchy_shell_dirs -> omarchy_shell_pids (the
#   function name keeps the fork's existing omarchy_ identifier style, as
#   the rename map never touched it), OMARCHY_PATH -> HEXCIRI_PATH,
#   bin/omarchy-launch-shell -> bin/hexciri-launch-shell. Prior patches 08,
#   111, 140 touch restart-shell but not this region.
# - SKIPPED: tests (no test/ dir in FORK_OUT).
#
# Standalone: bash v2/patches/161-deleted-worktree-shell.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "161-deleted-worktree-shell.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "161-deleted-worktree-shell.sh: $1" >&2; exit 1; }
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

step "Porting upstream edits (deleted-worktree-shell)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 161 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('bin/hexciri-restart-shell',
     '# hexciri-shell cannot reach it, and until it is gone it keeps the\n# notification server and polkit agent from the fresh shell. Only a config\n# inside an Hexciri tree counts, so someone\'s own Quickshell config stays.\nomarchy_shell_dirs() {\n  local dir\n\n  while IFS= read -r dir; do\n    [[ -x ${dir%/shell}/bin/hexciri-launch-shell ]] && printf \'%s\\n\' "$dir"\n  done < <(quickshell list -a -j 2>/dev/null |\n    jq -r \'.[].config_path | select(endswith("/shell/shell.qml")) | rtrimstr("/shell.qml")\' 2>/dev/null)\n}', '# A worktree is often deleted while its shell still runs, leaving nothing on\n# disk to recognise, so the shell\'s own HEXCIRI_PATH naming its tree counts too.\nomarchy_shell_pids() {\n  local pid dir tree\n\n  while IFS=$\'\\t\' read -r pid dir; do\n    tree=${dir%/shell}\n    if [[ -x $tree/bin/hexciri-launch-shell ]] ||\n      tr \'\\0\' \'\\n\' <"/proc/$pid/environ" 2>/dev/null | grep -Fxq "HEXCIRI_PATH=$tree"; then\n      printf \'%s\\n\' "$pid"\n    fi\n  done < <(quickshell list -a -j 2>/dev/null |\n    jq -r \'.[] | select(.config_path | endswith("/shell/shell.qml")) | "\\(.pid)\\t\\(.config_path | rtrimstr("/shell.qml"))"\' 2>/dev/null)\n}',
     'restart-shell: list shells by pid, recognising deleted worktrees'),
    ('bin/hexciri-restart-shell',
     'while timeout 30 quickshell kill -p "$CONFIG_DIR" --any-display >/dev/null 2>&1; do :; done\nwhile IFS= read -r dir; do\n  timeout 30 quickshell kill -p "$dir" --any-display >/dev/null 2>&1\ndone < <(omarchy_shell_dirs)\n\ndeadline=$((SECONDS + 30))\nwhile (( SECONDS < deadline )) && [[ -n $(omarchy_shell_dirs) ]]; do\n  sleep 0.1\ndone', '# By pid, not path: Quickshell refuses a path whose config is gone.\nwhile timeout 30 quickshell kill -p "$CONFIG_DIR" --any-display >/dev/null 2>&1; do :; done\nwhile IFS= read -r pid; do\n  timeout 30 quickshell kill --pid "$pid" >/dev/null 2>&1\ndone < <(omarchy_shell_pids)\n\ndeadline=$((SECONDS + 30))\nwhile (( SECONDS < deadline )) && [[ -n $(omarchy_shell_pids) ]]; do\n  sleep 0.1\ndone',
     'restart-shell: kill by pid'),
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
print("patch 161: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q 'omarchy_shell_pids' "$FORK_OUT/bin/hexciri-restart-shell" || die "restart-shell lost omarchy_shell_pids"
grep -q 'quickshell kill --pid' "$FORK_OUT/bin/hexciri-restart-shell" || die "restart-shell lost kill --pid"
if grep -q 'omarchy_shell_dirs' "$FORK_OUT/bin/hexciri-restart-shell"; then
  die "restart-shell still lists shells by dir"
fi
bash -n "$FORK_OUT/bin/hexciri-restart-shell" || die "hexciri-restart-shell fails bash -n"
printf 'deleted worktree shell patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 161: deleted worktree shells stopped on restart (tests skipped)"
