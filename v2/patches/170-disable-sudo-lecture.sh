#!/usr/bin/env bash
# Hexciri fork patch 170: disable the sudo first-time lecture
# (upstream #20531, commit f9ba2ff).
#
# What upstream does:
# - New etc/sudoers.d/omarchy-sudo-no-lecture with one line:
#   `Defaults lecture=never`, so first-time sudo users are not shown
#   the lecture. The sudoers test gains the matching expectation.
# - Test file skipped (no test/ dir in FORK_OUT).
#
# Fork adaptations:
# - Renamed omarchy -> hexciri (etc/sudoers.d/hexciri-sudo-no-lecture).
# - The file does not exist at the pin (f9ba2ff is post-pin), so the
#   fork phase cannot copy it from upstream; this patch stages it in
#   FORK_OUT directly.
# - The fork carries no other etc/sudoers.d files from upstream (only
#   theme-browser is staged and installed), so install.sh gets a new
#   install step for this file, mirroring the theme-browser step
#   (visudo -cf check, sudo install -Dm440, warn-not-die on failure).
#   It is placed right after the theme-browser block.
#
# Standalone: bash v2/patches/170-disable-sudo-lecture.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "170-disable-sudo-lecture.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "170-disable-sudo-lecture.sh: $1" >&2; exit 1; }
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
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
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
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}

# --- 1. No-lecture sudoers drop-in (upstream #20531, renamed) ---
step "Staging hexciri-sudo-no-lecture (upstream #20531)"
install_new_file "etc/sudoers.d/hexciri-sudo-no-lecture" 644 <<'HEXCIRI_EOF_SUDO_NO_LECTURE'
Defaults lecture=never
HEXCIRI_EOF_SUDO_NO_LECTURE

# --- 2. install.sh edit: install the no-lecture drop-in ---
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 170 install.sh edit failed"; }
import sys
installer_dir = sys.argv[1]
fp = installer_dir + "/install.sh"
s = open(fp).read()
old = (
    'else\n'
    '  warn "fork etc/sudoers.d/hexciri-theme-browser not found, theme switch falls back to pkexec"\n'
    'fi\n'
    'if command -v brave-origin >/dev/null 2>&1; then\n'
)
new = (
    'else\n'
    '  warn "fork etc/sudoers.d/hexciri-theme-browser not found, theme switch falls back to pkexec"\n'
    'fi\n'
    '# Patch 170: disable the sudo first-time lecture (upstream #20531).\n'
    '# The fork carries no other etc/sudoers.d files from upstream (only\n'
    '# theme-browser is staged), so this one is staged by the patch and\n'
    '# installed here, visudo-checked like theme-browser above.\n'
    'if [ -f "$FORK_OUT/etc/sudoers.d/hexciri-sudo-no-lecture" ]; then\n'
    '  TMP_SUDOERS="$(mktemp)"\n'
    '  cp -a "$FORK_OUT/etc/sudoers.d/hexciri-sudo-no-lecture" "$TMP_SUDOERS"\n'
    '  if visudo -cf "$TMP_SUDOERS" >/dev/null 2>&1; then\n'
    '    sudo install -Dm440 "$TMP_SUDOERS" /etc/sudoers.d/hexciri-sudo-no-lecture && info "Installed: /etc/sudoers.d/hexciri-sudo-no-lecture (sudo first-time lecture disabled)" || warn "could not install /etc/sudoers.d/hexciri-sudo-no-lecture"\n'
    '  else\n'
    '    warn "sudoers hexciri-sudo-no-lecture failed visudo -cf, NOT installed"\n'
    '  fi\n'
    '  rm -f "$TMP_SUDOERS"\n'
    'else\n'
    '  warn "fork etc/sudoers.d/hexciri-sudo-no-lecture not found, sudo first-time lecture stays on"\n'
    'fi\n'
    'if command -v brave-origin >/dev/null 2>&1; then\n'
)
# Patch 170 fix (2026-12-06): the "already present" check used the whole
# `new` block, which spans from the theme-browser `fi` to the brave-origin
# line. Patch 179's sudoers-splash edit inserts its own block between the
# theme-browser `fi` and the "# Patch 170:" comment, so on the re-exec
# replay neither `new` (theme-browser fi must directly precede the Patch 170
# comment) nor `old` (theme-browser fi must directly precede brave-origin)
# matches, and the patch dies with count 0. Check a short marker only the
# applied step has instead (patch 178 pattern).
marker = 'if [ -f "$FORK_OUT/etc/sudoers.d/hexciri-sudo-no-lecture" ]; then'
if marker in s:
    print("install.sh: no-lecture sudoers install step: already present, skipping")
elif s.count(old) != 1:
    print("ERROR: anchor not found exactly once in install.sh (count %d): theme-browser block end" % s.count(old), file=sys.stderr)
    sys.exit(1)
else:
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    print("patched: install.sh: no-lecture sudoers install step")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 170 edit"
[ "$(cat "$FORK_OUT/etc/sudoers.d/hexciri-sudo-no-lecture")" = "Defaults lecture=never" ] || die "no-lecture drop-in does not contain exactly 'Defaults lecture=never'"
visudo -cf "$FORK_OUT/etc/sudoers.d/hexciri-sudo-no-lecture" >/dev/null 2>&1 || die "no-lecture drop-in fails visudo -cf"
grep -q 'hexciri-sudo-no-lecture' "$INSTALLER_DIR/install.sh" || die "install.sh lost the no-lecture sudoers install step"
grep -q 'visudo -cf "$TMP_SUDOERS"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the visudo check on the no-lecture step"
if grep -q 'omarchy' "$FORK_OUT/etc/sudoers.d/hexciri-sudo-no-lecture"; then
  die "upstream 'omarchy' reference survived in the no-lecture drop-in"
fi
printf 'disable sudo lecture patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 170: disable the sudo first-time lecture (upstream #20531; Defaults lecture=never)"
