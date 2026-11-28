#!/usr/bin/env bash
# Hexciri fork patch 102: superwhisper-bin via a vendored repack.
# Low priority. Dictation tool, not an agent.
#
# superwhisper-bin (Superwhisper dictation, 1.3.1) lives in NEITHER
# the Arch repos NOR the AUR, so neither hexciri-pkg-add nor
# hexciri-pkg-aur-add can install it. It lives in omacom/omarchy-pkgs
# (pkgbuilds/superwhisper-bin/PKGBUILD), which repacks the vendor's
# Linux release from superwhisper.com, so Hexciri vendors that
# PKGBUILD the same way patch 101 vendored plain.
#
# LICENSE NOTE: LicenseRef-proprietary + MIT. The proprietary binary
# is NOT redistributed here: makepkg downloads the vendor release
# from tux.superwhisper.com at build time and verifies it by sha256
# AND minisign (linux-release.pub, vendored alongside). The MIT part
# covers the packaging scripts.
#
# Follows patch 101's repack pattern exactly:
#   1. PKGBUILD + its six local files live in the repo at
#      v2/repacks/superwhisper-bin/ (PKGBUILD, linux-release.pub,
#      superwhisper, superwhisper.service, superwhisper.desktop,
#      superwhisper-url.desktop, setup-user).
#   2. This patch copies them into the fork at
#      install/repacks/superwhisper-bin/, placed to
#      /usr/share/hexciri/install/repacks/superwhisper-bin/.
#   3. The call site switches to the shared repack installer patch
#      101 created: hexciri-install-dictation-superwhisper now runs
#      hexciri-pkg-repack-add superwhisper-bin. The helper is only
#      created here if patch 101 did not already create it (same
#      content; a different existing helper dies loud instead of
#      being overwritten).
#   4. No fingerprint change here: patch 101 already hashes
#      v2/repacks/* into patch_fingerprint() and both
#      installer_tree_sha() copies, so this repack is covered.
#
# Verified live 2026-11-28: the x86_64 1.3.1 tarball + minisig sha256s
# match the vendored PKGBUILD. (Minisign itself is a makedepend, so
# the signature check runs on the live machine at build time; the VM
# has no minisign to check it with.) The vendored setup-user and
# launcher wrapper rename the runtime paths to hexciri (plugins dir,
# hexciri-shell, hexciri-fcitx5.service); every
# superwhisper-omarchy-* artifact and omarchy-plugin bundle path
# stays, those are the vendor release's own names.
#
# Standalone: bash v2/patches/102-superwhisper-bin-repack.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A missing source file or anchor dies loudly, so
#   a real upstream drift or an unstaged repack fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "102-superwhisper-bin-repack.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
_count_patched() { grep -c '^patched: ' "$1" || true; }

# --- 1. install-dictation-superwhisper: superwhisper-bin via repack ---
step "Switching superwhisper-bin to the vendored repack"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 102 call-site edit failed"; }
import sys

root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-install-dictation-superwhisper",
     "hexciri-pkg-add superwhisper-bin",
     "hexciri-pkg-repack-add superwhisper-bin",
     "install-dictation-superwhisper: superwhisper-bin -> pkg-repack-add"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot switch %s" % (rel, label), file=sys.stderr)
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
print("superwhisper call-site patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
CHANGED=$((CHANGED + $(_count_patched "$_PY_OUT")))
rm -f "$_PY_OUT"

# --- 2. hexciri-pkg-repack-add: reuse patch 101's helper, create if missing ---
# Content must be identical to patch 101's helper: if patch 101 already
# ran, this is a no-op skip; if it exists with different content, die.
step "Reusing bin/hexciri-pkg-repack-add (created by patch 101)"
_HELPER_TMP="$(mktemp)"
cat >"$_HELPER_TMP" <<'HELPER'
#!/bin/bash
# hexciri-pkg-repack-add: install Hexciri-vendored repack packages.
#
# A repack is a package that lives in NEITHER the Arch repos NOR the
# AUR: its PKGBUILD is vendored in the fork tree at
# /usr/share/hexciri/install/repacks/<pkg>/ (from v2/repacks/<pkg>/ in
# the Hexciri repo, copied there by the fork patch that ships it).
# This helper builds it with makepkg (as the user, never as root) and
# installs the built package with pacman -U, then verifies with
# pacman -Q, the same post-install check hexciri-pkg-aur-add does.
#
# Usage: hexciri-pkg-repack-add <pkg>...
# Env: HEXCIRI_PATH (default /usr/share/hexciri), HEXCIRI_REPACKS_DIR
# (override, for testing). Exits 1 on the first failure; already
# installed packages are skipped, like hexciri-pkg-aur-add.
# Requires: makepkg (base-devel, installed by the Hexciri installer)
# and sudo for the makedepends install and the final pacman -U.

set -euo pipefail

REPACKS_DIR="${HEXCIRI_REPACKS_DIR:-${HEXCIRI_PATH:-/usr/share/hexciri}/install/repacks}"

if (( EUID == 0 )); then
  echo "Error: hexciri-pkg-repack-add must run as the user, not root (makepkg refuses to build as root)" >&2
  exit 1
fi

(( $# > 0 )) || { echo "Usage: hexciri-pkg-repack-add <package>..." >&2; exit 1; }

build=""
cleanup() { if [ -n "$build" ]; then rm -rf "$build"; fi; }  # must exit 0 when build is empty, or the EXIT trap fails a good install
trap cleanup EXIT

for pkg in "$@"; do
  if pacman -Q -- "$pkg" &>/dev/null; then
    echo "$pkg is already installed, skipping"
    continue
  fi
  src="$REPACKS_DIR/$pkg"
  [ -f "$src/PKGBUILD" ] || { echo "Error: no vendored repack for '$pkg' (missing $src/PKGBUILD); this package needs a fork patch that vendors it" >&2; exit 1; }
  build="$(mktemp -d)"
  cp -a "$src/." "$build/"
  ( cd "$build" && makepkg -s --noconfirm ) || { echo "Error: makepkg failed for $pkg" >&2; exit 1; }
  built=( "$build"/*.pkg.tar.zst )
  [ -e "${built[0]}" ] || { echo "Error: makepkg built no package for $pkg" >&2; exit 1; }
  sudo pacman -U --noconfirm --needed -- "${built[@]}" || { echo "Error: pacman -U failed for $pkg" >&2; exit 1; }
  if ! pacman -Q -- "$pkg" &>/dev/null; then
    echo "Error: Package '$pkg' did not install" >&2
    exit 1
  fi
  rm -rf "$build"
  build=""
  echo "Installed $pkg from vendored repack"
done
HELPER
if [ -f "$FORK_OUT/bin/hexciri-pkg-repack-add" ]; then
  if cmp -s "$_HELPER_TMP" "$FORK_OUT/bin/hexciri-pkg-repack-add"; then
    printf 'hexciri-pkg-repack-add: already present, skipping\n' >>"$_patch_log"
  else
    rm -f "$_HELPER_TMP"
    die "bin/hexciri-pkg-repack-add already exists with different content, refusing to overwrite it"
  fi
else
  mkdir -p "$FORK_OUT/bin"
  cp -a "$_HELPER_TMP" "$FORK_OUT/bin/hexciri-pkg-repack-add"
  chmod 755 "$FORK_OUT/bin/hexciri-pkg-repack-add"  # 755, not +x: mktemp made it 600 and the installer chmods bin/* BEFORE patches run
  printf 'patched: bin/hexciri-pkg-repack-add created (shared repack installer, patch 101 absent)\n' >>"$_patch_log"
  CHANGED=$((CHANGED + 1))
fi
rm -f "$_HELPER_TMP"

# --- 3. Vendor the superwhisper-bin repack into the fork ---
step "Vendoring the superwhisper-bin repack into the fork"
_REPACK_SRC="$HEXCIRI_REPO_ROOT/v2/repacks/superwhisper-bin"
_REPACK_DST="$FORK_OUT/install/repacks/superwhisper-bin"
for _rf in PKGBUILD linux-release.pub superwhisper superwhisper.service superwhisper.desktop superwhisper-url.desktop setup-user; do
  [ -f "$_REPACK_SRC/$_rf" ] || die "repack source missing, cannot vendor superwhisper-bin: $_REPACK_SRC/$_rf (is v2/repacks/superwhisper-bin/ staged in the repo?)"
done
unset _rf
mkdir -p "$_REPACK_DST"
for _rf in PKGBUILD linux-release.pub superwhisper superwhisper.service superwhisper.desktop superwhisper-url.desktop setup-user; do
  if [ -f "$_REPACK_DST/$_rf" ] && cmp -s "$_REPACK_SRC/$_rf" "$_REPACK_DST/$_rf"; then
    printf 'install/repacks/superwhisper-bin/%s: already present, skipping\n' "$_rf" >>"$_patch_log"
  else
    cp -a "$_REPACK_SRC/$_rf" "$_REPACK_DST/$_rf"
    printf 'patched: vendored install/repacks/superwhisper-bin/%s\n' "$_rf" >>"$_patch_log"
    CHANGED=$((CHANGED + 1))
  fi
done
unset _rf

# --- 4. Everything edited must still parse; the vendored PKGBUILD too ---
bash -n "$FORK_OUT/bin/hexciri-install-dictation-superwhisper" || die "bash -n failed on patched hexciri-install-dictation-superwhisper"
bash -n "$FORK_OUT/bin/hexciri-pkg-repack-add" || die "bash -n failed on hexciri-pkg-repack-add"
bash -n "$_REPACK_DST/PKGBUILD" || die "bash -n failed on vendored superwhisper-bin PKGBUILD"
bash -n "$_REPACK_DST/superwhisper" || die "bash -n failed on vendored superwhisper launcher wrapper"
bash -n "$_REPACK_DST/setup-user" || die "bash -n failed on vendored superwhisper setup-user"
( cd "$_REPACK_DST" && bash -c 'source ./PKGBUILD; [ "$pkgname" = "superwhisper-bin" ] && [ -n "$pkgver" ]' ) || die "vendored superwhisper-bin PKGBUILD does not source as superwhisper-bin with a version"

printf 'superwhisper-bin repack patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 102: superwhisper-bin installs from the vendored repack now (v2/repacks/superwhisper-bin/, proprietary + MIT, built by hexciri-pkg-repack-add)"
