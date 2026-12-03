#!/usr/bin/env bash
# Hexciri fork patch 101: plain via a vendored repack (FIRST repack).
#
# plain (Omarchy's text editor for config files, 0.4.2, MIT) lives in
# NEITHER the Arch repos NOR the AUR, so neither hexciri-pkg-add nor
# hexciri-pkg-aur-add can install it. It lives in omacom/omarchy-pkgs
# (pkgbuilds/plain/PKGBUILD, builds github.com/omacom/plain v0.4.2),
# so Hexciri vendors that PKGBUILD instead of re-deriving it.
#
# This patch ESTABLISHES the first repack pattern in the fork (no live
# repack pattern existed before it: the only vendored PKGBUILD in the
# repo, v2/hexciri-settings/pkgbuild/PKGBUILD, is not referenced by
# install.sh and nothing is ever built from it). The pattern:
#   1. The PKGBUILD + its local files live in the repo at
#      v2/repacks/<pkg>/ (here: PKGBUILD + plain.install). They are
#      staged with this patch and land in the repo at those paths.
#   2. This patch copies them into the fork at
#      install/repacks/<pkg>/, which the placement step copies whole
#      to /usr/share/hexciri/install/repacks/<pkg>/ (install/ is one
#      of the eight placed fork dirs).
#   3. bin/hexciri-pkg-repack-add (new, created here, reused by later
#      repack patches) builds the vendored PKGBUILD with makepkg as
#      the user and installs the result with pacman -U.
#   4. The call site switches to it: hexciri-default-editor's plain
#      arm now runs hexciri-pkg-repack-add plain.
#   5. Fingerprints: v2/repacks/* is hashed into patch_fingerprint()
#      and installer_tree_sha() in v2/install.sh, and into
#      installer_tree_sha() in v2/hexciri-update-hexciri, so a
#      repack-only change (e.g. a future plain version bump with no
#      patch edit) still moves the fingerprints and the updater does
#      not reuse the cached fork or light-sync past it.
#
# Verified live 2026-11-28: the v0.4.2 source tarball sha256 matches
# the vendored PKGBUILD, and the PKGBUILD's pkgbuild/plain.svg +
# plain.desktop come from inside that source tarball, not from
# omarchy-pkgs, so the only vendored local file is plain.install.
# The vendored PKGBUILD renames only its pkgdesc (Omarchy -> Hexciri);
# build, source, and hashes are verbatim upstream.
#
# Standalone: bash v2/patches/101-plain-repack.sh [FORK_OUT]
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
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "101-plain-repack.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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

# --- 1. default-editor: plain installs from the vendored repack ---
step "Switching plain to the vendored repack"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 101 call-site edit failed"; }
import sys

root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-default-editor",
     "plain) hexciri-pkg-add plain ;;",
     "plain) hexciri-pkg-repack-add plain ;;",
     "default-editor: plain -> pkg-repack-add"),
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
print("plain call-site patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
CHANGED=$((CHANGED + $(_count_patched "$_PY_OUT")))
rm -f "$_PY_OUT"

# --- 2. hexciri-pkg-repack-add: the shared repack installer (new bin) ---
# Created here; later repack patches reuse it and only create it when
# it is missing. If it exists with different content, die: a silently
# overwritten helper would hide a divergent repack installer.
step "Installing bin/hexciri-pkg-repack-add (shared repack installer)"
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
  printf 'patched: bin/hexciri-pkg-repack-add created (shared repack installer)\n' >>"$_patch_log"
  CHANGED=$((CHANGED + 1))
fi
rm -f "$_HELPER_TMP"

# --- 3. Vendor the plain repack into the fork (install/repacks/plain/) ---
# The placement step copies FORK_OUT/install whole to /usr/share/hexciri,
# so install/repacks/plain/ lands at /usr/share/hexciri/install/repacks/plain/.
step "Vendoring the plain repack into the fork"
_REPACK_SRC="$HEXCIRI_REPO_ROOT/v2/repacks/plain"
_REPACK_DST="$FORK_OUT/install/repacks/plain"
for _rf in PKGBUILD plain.install; do
  [ -f "$_REPACK_SRC/$_rf" ] || die "repack source missing, cannot vendor plain: $_REPACK_SRC/$_rf (is v2/repacks/plain/ staged in the repo?)"
done
unset _rf
mkdir -p "$_REPACK_DST"
for _rf in PKGBUILD plain.install; do
  if [ -f "$_REPACK_DST/$_rf" ] && cmp -s "$_REPACK_SRC/$_rf" "$_REPACK_DST/$_rf"; then
    printf 'install/repacks/plain/%s: already present, skipping\n' "$_rf" >>"$_patch_log"
  else
    cp -a "$_REPACK_SRC/$_rf" "$_REPACK_DST/$_rf"
    printf 'patched: vendored install/repacks/plain/%s\n' "$_rf" >>"$_patch_log"
    CHANGED=$((CHANGED + 1))
  fi
done
unset _rf

# --- 4. Fingerprints: a repack-only change must move them ---
# v2/repacks/* is hashed into patch_fingerprint() and installer_tree_sha()
# in v2/install.sh, and into installer_tree_sha() in
# v2/hexciri-update-hexciri. Without this, a future plain version bump
# that touches only v2/repacks/plain/PKGBUILD would leave every hash
# unchanged and the updater would reuse the cached fork / light-sync
# past it, so the bump would never land.
step "Hashing v2/repacks/* into the fingerprints"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 101 fingerprint edit failed"; }
import sys

repo, installer_dir = sys.argv[1], sys.argv[2]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)

def _write_atomic(path, text):
    # Patch 105: atomic write (temp file in the same dir + os.replace).
    # A truncate-and-rewrite of v2/install.sh while bash is executing it
    # invalidates bash's file offset and crashes the running installer
    # (Dec 1 2026 laptop update + Dec 3 2026 fresh bootstrap both died at
    # the menu-jsonc heredoc, install.sh line 3288). os.replace swaps the
    # inode instead, so the running bash keeps reading the old, consistent
    # inode; install.sh re-execs itself after the patch phase to pick the
    # new code up. The target's mode is preserved on the new inode.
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


def _edit(path, anchor, new, marker, label):
    try:
        with open(path) as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not found, cannot add the repacks hash (%s)" % (path, label))
    if marker in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(anchor) != 1:
        _die('anchor occurs %d times in %s, want exactly 1 (%s)' % (s.count(anchor), path, label))
    s = s.replace(anchor, new, 1)
    _write_atomic(path, s)
    changed.append(label)
    print("patched: %s" % label)


# 4a. install.sh patch_fingerprint(): hash the repack files after the
# fixed repo-file loop. The _ff loop is unique to this function.
installer = installer_dir + "/install.sh"
_ff_tail = ('      if [ -f "$_ff" ]; then sha256sum "$_ff"; else printf \'missing %s\\n\' "$_ff"; fi\n'
            '    done\n')
_ff_new = (_ff_tail
           + '    # Repacks (patch 101): PKGBUILDs vendored at v2/repacks/<pkg>/\n'
           '    # are copied into the fork by their patches, so a repack-only\n'
           '    # change must move this fingerprint too, or the updater would\n'
           '    # reuse the cached fork and never land it.\n'
           '    for _rf in "$HEXCIRI_REPO_ROOT"/v2/repacks/*/*; do\n'
           '      [ -f "$_rf" ] && sha256sum "$_rf"\n'
           '    done\n')
_edit(installer, _ff_tail, _ff_new,
      'for _rf in "$HEXCIRI_REPO_ROOT"/v2/repacks/*/*',
      "install.sh patch_fingerprint() now hashes v2/repacks/*")

# 4b. install.sh installer_tree_sha(): same hash, INSTALLER_DIR-based.
# The anchor carries the _ts loop plus the following patch_fingerprint
# line, because the missing-patches-dir else branch alone is identical
# in this function and in patch_fingerprint().
_tree_anchor = ('    if [ -d "$INSTALLER_DIR/patches" ]; then\n'
                '      for _ts in "$INSTALLER_DIR"/patches/*; do\n'
                '        [ -f "$_ts" ] && sha256sum "$_ts"\n'
                '      done\n'
                '    else\n'
                '      printf \'missing patches dir %s\\n\' "$INSTALLER_DIR/patches"\n'
                '    fi\n'
                '  } | sha256sum | cut -d\' \' -f1\n'
                '}\n'
                'patch_fingerprint() {\n')
_tree_new = ('    if [ -d "$INSTALLER_DIR/patches" ]; then\n'
             '      for _ts in "$INSTALLER_DIR"/patches/*; do\n'
             '        [ -f "$_ts" ] && sha256sum "$_ts"\n'
             '      done\n'
             '    else\n'
             '      printf \'missing patches dir %s\\n\' "$INSTALLER_DIR/patches"\n'
             '    fi\n'
             '    # Repacks (patch 101): see patch_fingerprint() above.\n'
             '    if [ -d "$INSTALLER_DIR/repacks" ]; then\n'
             '      for _ts in "$INSTALLER_DIR"/repacks/*/*; do\n'
             '        [ -f "$_ts" ] && sha256sum "$_ts"\n'
             '      done\n'
             '    else\n'
             '      printf \'missing repacks dir %s\\n\' "$INSTALLER_DIR/repacks"\n'
             '    fi\n'
             '  } | sha256sum | cut -d\' \' -f1\n'
             '}\n'
             'patch_fingerprint() {\n')
_edit(installer, _tree_anchor, _tree_new,
      'for _ts in "$INSTALLER_DIR"/repacks/*/*',
      "install.sh installer_tree_sha() now hashes v2/repacks/*")

# 4c. v2/hexciri-update-hexciri installer_tree_sha(): the updater
# computes NEW_SHA with its own copy of this function, so it needs the
# same hash or a repack-only bump would look unchanged and the update
# would skip before the installer ever runs.
updater = repo + "/v2/hexciri-update-hexciri"
_up_anchor = ('      printf \'missing patches dir %s\\n\' "$_root/v2/patches"\n'
              '    fi\n'
              '  } | sha256sum | cut -d\' \' -f1\n'
              '}\n')
_up_new = ('      printf \'missing patches dir %s\\n\' "$_root/v2/patches"\n'
           '    fi\n'
           '    # Repacks (patch 101): see install.sh installer_tree_sha().\n'
           '    if [ -d "$_root/v2/repacks" ]; then\n'
           '      for _ts in "$_root"/v2/repacks/*/*; do\n'
           '        [ -f "$_ts" ] && sha256sum "$_ts"\n'
           '      done\n'
           '    else\n'
           '      printf \'missing repacks dir %s\\n\' "$_root/v2/repacks"\n'
           '    fi\n'
           '  } | sha256sum | cut -d\' \' -f1\n'
           '}\n')
_edit(updater, _up_anchor, _up_new,
      'for _ts in "$_root"/v2/repacks/*/*',
      "hexciri-update-hexciri installer_tree_sha() now hashes v2/repacks/*")

print("plain fingerprint patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
CHANGED=$((CHANGED + $(_count_patched "$_PY_OUT")))
rm -f "$_PY_OUT"

# --- 5. Everything edited must still parse; the vendored PKGBUILD too ---
bash -n "$FORK_OUT/bin/hexciri-default-editor" || die "bash -n failed on patched hexciri-default-editor"
bash -n "$FORK_OUT/bin/hexciri-pkg-repack-add" || die "bash -n failed on new hexciri-pkg-repack-add"
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on install.sh after the fingerprint edit"
bash -n "$HEXCIRI_REPO_ROOT/v2/hexciri-update-hexciri" || die "bash -n failed on hexciri-update-hexciri after the fingerprint edit"
bash -n "$_REPACK_DST/PKGBUILD" || die "bash -n failed on vendored plain PKGBUILD"
( cd "$_REPACK_DST" && bash -c 'source ./PKGBUILD; [ "$pkgname" = "plain" ] && [ -n "$pkgver" ]' ) || die "vendored plain PKGBUILD does not source as plain with a version"

printf 'plain repack patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 101: plain installs from the vendored repack now (first repack: v2/repacks/plain/, built by hexciri-pkg-repack-add)"
