#!/usr/bin/env bash
# Hexciri fork patch 100: install lib32-nvidia-580xx-utils from the AUR
# as-is, gated on the NVIDIA 580xx driver stack being in use.
#
# Upstream install-gaming-gpu-lib32 picks the lib32 NVIDIA package by
# hardware: Turing-or-newer (GSP) gets lib32-nvidia-utils from multilib,
# Maxwell/Pascal/Volta (no GSP) gets lib32-nvidia-580xx-utils. The
# 580xx package lives ONLY in the AUR (verified live 2026-11-28: AUR
# 580.196.07-1, current, not out of date; conflicts lib32-nvidia-utils,
# provides lib32-nvidia-utils=580.196.07), so the single pacman call
# that installed the whole PACKAGES array failed the entire lib32
# install on every pre-Turing machine.
#
# The fix splits the install, patch 13's retroarch pattern: repo
# packages keep the pacman call, the 580xx package gets its own yay
# call. The gate is two parts, both must hold:
#   1. hexciri-hw-nvidia-without-gsp (the upstream hardware check that
#      already selected the 580xx branch), AND
#   2. hexciri-pkg-present nvidia-580xx-utils (the 64-bit 580xx stack
#      is actually installed: Hexciri's GPU step installs
#      nvidia-580xx-dkms + nvidia-580xx-utils from the AUR on Pascal,
#      so on the machines this is for, the stack is already there).
# A pre-Turing card running the current driver instead gets a skip
# message and nothing installed, rather than a lib32 package that
# conflicts with the lib32-nvidia-utils its driver owns.
#
# Standalone: bash v2/patches/100-lib32-nvidia-580xx-utils.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "100-lib32-nvidia-580xx-utils.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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

# --- lib32-nvidia-580xx-utils: own yay call, gated on the 580xx stack ---
step "Splitting lib32-nvidia-580xx-utils onto its own AUR call (gated)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 100 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
OLD = """if hexciri-hw-nvidia-gsp; then
  PACKAGES+=(lib32-nvidia-utils)
elif hexciri-hw-nvidia-without-gsp; then
  PACKAGES+=(lib32-nvidia-580xx-utils)
fi

if (( ${#PACKAGES[@]} > 0 )); then
  hexciri-pkg-add "${PACKAGES[@]}"
fi
"""

NEW = """# lib32-nvidia-580xx-utils is AUR-only (verified 2026-11-28: AUR
# 580.196.07-1, conflicts lib32-nvidia-utils) and must never ride the
# pacman call with the repo packages, so it gets its own yay call.
# Gate: the 580xx driver stack must actually be in use. Hexciri's GPU
# step installs nvidia-580xx-dkms + nvidia-580xx-utils from the AUR on
# Pascal, so on the machines this is for the 64-bit stack is already
# installed; a pre-Turing card on the current driver instead gets
# nothing here, not a lib32 package conflicting with the
# lib32-nvidia-utils its driver owns.
AUR_PACKAGES=()
if hexciri-hw-nvidia-gsp; then
  PACKAGES+=(lib32-nvidia-utils)
elif hexciri-hw-nvidia-without-gsp; then
  if hexciri-pkg-present nvidia-580xx-utils; then
    AUR_PACKAGES+=(lib32-nvidia-580xx-utils)
  else
    echo "Skipping lib32-nvidia-580xx-utils: the 580xx driver stack (nvidia-580xx-utils) is not installed on this machine."
  fi
fi

if (( ${#PACKAGES[@]} > 0 )); then
  hexciri-pkg-add "${PACKAGES[@]}"
fi
if (( ${#AUR_PACKAGES[@]} > 0 )); then
  hexciri-pkg-aur-add "${AUR_PACKAGES[@]}"
fi
"""

REPLACEMENTS = [
    ("bin/hexciri-install-gaming-gpu-lib32",
     OLD,
     NEW,
     "gpu-lib32: lib32-nvidia-580xx-utils -> own pkg-aur-add call, gated on nvidia-580xx-utils installed"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot split %s" % (rel, label), file=sys.stderr)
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
print("lib32-nvidia-580xx-utils patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$_PY_EDITS
rm -f "$_PY_OUT"

# The edited file must still parse.
bash -n "$FORK_OUT/bin/hexciri-install-gaming-gpu-lib32" || die "bash -n failed on patched hexciri-install-gaming-gpu-lib32"

printf 'lib32-nvidia-580xx-utils patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 100: lib32-nvidia-580xx-utils installs from the AUR on its own call, gated on the 580xx driver stack being installed"
