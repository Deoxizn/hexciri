#!/usr/bin/env bash
# Hexciri fork patch 156: remove Super + P as the default pseudo window
# hotkey (upstream #20771, d872786).
#
# What upstream does: pseudo tiling only applies to the dwindle layout, shows
# no change unless the window's natural size is smaller than its tile, and
# leaves a sticky state behind that is easy to trip by accident. Super + T
# and the single window aspect ratio toggle cover what it was for. Deletes
# the tiling.lua bind and the keybindings.json row.
#
# Fork evaluation:
# - PORTED whole: both deletions. The fork's tiling.lua line and
#   keybindings.json row match the upstream pre-images exactly.
# - SKIPPED: manual/07-hotkeys.md (not in FORK_OUT).
#
# Standalone: bash v2/patches/156-super-p-removal.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "156-super-p-removal.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "156-super-p-removal.sh: $1" >&2; exit 1; }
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

step "Porting upstream edits (super-p-removal)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 156 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('default/hypr/bindings/tiling.lua',
     'o.bind("SUPER + P", "Pseudo window", hl.dsp.window.pseudo())\n', '',
     'tiling.lua: drop Super+P pseudo bind'),
    ('default/i18n/en/keybindings.json',
     '  "Pseudo window": "Pseudo window",\n', '',
     'keybindings.json: drop Pseudo window row'),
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
print("patch 156: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
if grep -q 'SUPER + P' "$FORK_OUT/default/hypr/bindings/tiling.lua"; then
  die "tiling.lua still binds Super+P"
fi
if grep -q 'Pseudo window' "$FORK_OUT/default/i18n/en/keybindings.json"; then
  die "keybindings.json still lists Pseudo window"
fi
python3 -c "import json; json.load(open('$FORK_OUT/default/i18n/en/keybindings.json'))" || die "keybindings.json does not parse after the removal"
printf 'super-p removal patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 156: Super+P pseudo bind removed (manual skipped)"
