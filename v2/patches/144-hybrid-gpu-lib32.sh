#!/usr/bin/env bash
# Hexciri fork patch 144: hybrid-GPU gaming lib32 drivers, nvidia-prime,
# and Integrated-mode hints (upstream #20588).
#
# What upstream does: omarchy-install-gaming-gpu-lib32 adds nvidia-prime
# next to the lib32 NVIDIA driver in both hardware branches, falls back
# to the INSTALLED driver package (nvidia-580xx-utils, then nvidia-utils)
# when supergfxd's Integrated mode has detached the dGPU from PCI so the
# hardware probes return false, and prints a Switch-to-dGPU hint when
# Integrated mode is active on hybrid hardware; omarchy-launch-battlenet
# sends the same hint as a transient notification on launch; two new
# i18n keys (gpu.integratedActive, gpu.switchToDgpuHint) carry the text.
#
# Fork adaptations (patch 100's split is KEPT):
# - lib32-nvidia-580xx-utils stays on its own yay call (AUR_PACKAGES,
#   patch 100), gated on nvidia-580xx-utils being installed. Upstream's
#   fallback elifs would have put it on the pacman call; here the
#   580xx fallback goes to AUR_PACKAGES and nvidia-prime rides the
#   repo PACKAGES call, exactly like the hardware-probed 580xx branch.
# - nvidia-prime is a repo package, so it joins PACKAGES in every
#   branch, including the new installed-package fallbacks.
# - The hint text names the fork's menu row, "Switch to Hybrid GPU"
#   (Trigger > Hardware). Upstream's text says "Switch to dGPU", a
#   label the fork does not have (upstream renamed the row in a
#   different commit outside this batch); the i18n KEY keeps upstream's
#   name (gpu.switchToDgpuHint) so the call sites match.
# - The supergfxd-conf override env var is HEXCIRI_SUPERGFXD_CONF
#   (the fork's rename of OMARCHY_SUPERGFXD_CONF).
# - SKIPPED: test/shell.d/platform-app-hooks-test.sh (the fork has no
#   test/ dir in FORK_OUT; the new-bin behavior is covered by this
#   patch's sim instead).
#
# Standalone: bash v2/patches/144-hybrid-gpu-lib32.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "144-hybrid-gpu-lib32.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "144-hybrid-gpu-lib32.sh: $1" >&2; exit 1; }

step "Adding nvidia-prime and Integrated-mode hints (upstream #20588)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 144 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
OLD_LIB32 = """AUR_PACKAGES=()
if hexciri-hw-nvidia-gsp; then
  PACKAGES+=(lib32-nvidia-utils)
elif hexciri-hw-nvidia-without-gsp; then
  if hexciri-pkg-present nvidia-580xx-utils; then
    AUR_PACKAGES+=(lib32-nvidia-580xx-utils)
  else
    echo "Skipping lib32-nvidia-580xx-utils: the 580xx driver stack (nvidia-580xx-utils) is not installed on this machine."
  fi
fi
"""

NEW_LIB32 = """# Fall back to the installed NVIDIA driver package when supergfxd's Integrated
# mode has detached the dGPU from PCI. Check nvidia-580xx-utils before
# nvidia-utils because nvidia-580xx-utils provides nvidia-utils in pacman.
# Patch 100's split stays: lib32-nvidia-580xx-utils is AUR-only and keeps
# its own yay call, gated on the 580xx stack being installed; nvidia-prime
# is a repo package, so it rides the pacman call in every branch.
AUR_PACKAGES=()
if hexciri-hw-nvidia-gsp; then
  PACKAGES+=(lib32-nvidia-utils nvidia-prime)
elif hexciri-hw-nvidia-without-gsp; then
  if hexciri-pkg-present nvidia-580xx-utils; then
    AUR_PACKAGES+=(lib32-nvidia-580xx-utils)
    PACKAGES+=(nvidia-prime)
  else
    echo "Skipping lib32-nvidia-580xx-utils: the 580xx driver stack (nvidia-580xx-utils) is not installed on this machine."
  fi
elif hexciri-pkg-present nvidia-580xx-utils; then
  AUR_PACKAGES+=(lib32-nvidia-580xx-utils)
  PACKAGES+=(nvidia-prime)
elif hexciri-pkg-present nvidia-utils; then
  PACKAGES+=(lib32-nvidia-utils nvidia-prime)
fi
"""

OLD_LIB32_TAIL = """if (( ${#AUR_PACKAGES[@]} > 0 )); then
  hexciri-pkg-aur-add "${AUR_PACKAGES[@]}"
fi
"""

NEW_LIB32_TAIL = """if (( ${#AUR_PACKAGES[@]} > 0 )); then
  hexciri-pkg-aur-add "${AUR_PACKAGES[@]}"
fi

# Integrated mode has the dGPU detached, so games run on the iGPU: say so
# once, with the way back (upstream #20588). The fork's menu row is
# "Switch to Hybrid GPU", not upstream's newer "Switch to dGPU" label,
# so the hint text names the fork's row.
if grep -Eq '"mode"[[:space:]]*:[[:space:]]*"Integrated"' "${HEXCIRI_SUPERGFXD_CONF:-/etc/supergfxd.conf}" 2>/dev/null && hexciri-hw-hybrid-gpu; then
  echo ""
  echo "$(hexciri-i18n gpu.integratedActive). $(hexciri-i18n gpu.switchToDgpuHint)"
fi
"""

OLD_BNET = """if ! prefix_running; then
  match_dpi_to_monitor_scale
fi

env_args=(
"""

NEW_BNET = """if ! prefix_running; then
  match_dpi_to_monitor_scale
fi

# Integrated mode runs games on the iGPU: a transient hint, once per
# launch, with the way back (upstream #20588).
if grep -Eq '"mode"[[:space:]]*:[[:space:]]*"Integrated"' "${HEXCIRI_SUPERGFXD_CONF:-/etc/supergfxd.conf}" 2>/dev/null && hexciri-hw-hybrid-gpu; then
  hexciri-notification-send --transient -g "" \\
    "$(hexciri-i18n gpu.integratedActive)" \\
    "$(hexciri-i18n gpu.switchToDgpuHint)" </dev/null >/dev/null 2>&1 &
fi

env_args=(
"""

OLD_CLI = """  "gpu.enableDedicated": "Enable dedicated GPU and reboot?",
"""

NEW_CLI = """  "gpu.enableDedicated": "Enable dedicated GPU and reboot?",
  "gpu.integratedActive": "Running on integrated GPU",
  "gpu.switchToDgpuHint": "Switch to Hybrid GPU in Trigger > Hardware for better gaming performance.",
"""

REPLACEMENTS = [
    ("bin/hexciri-install-gaming-gpu-lib32",
     OLD_LIB32,
     NEW_LIB32,
     "gpu-lib32: nvidia-prime + installed-driver fallback (580xx keeps patch 100's AUR call)"),
    ("bin/hexciri-install-gaming-gpu-lib32",
     OLD_LIB32_TAIL,
     NEW_LIB32_TAIL,
     "gpu-lib32: Integrated-mode Switch to Hybrid GPU hint"),
    ("bin/hexciri-launch-battlenet",
     OLD_BNET,
     NEW_BNET,
     "launch-battlenet: transient Integrated-mode hint on launch"),
    ("default/i18n/en/cli.json",
     OLD_CLI,
     NEW_CLI,
     "cli.json: gpu.integratedActive + gpu.switchToDgpuHint keys"),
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
print("hybrid-gpu lib32 patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$_PY_EDITS
rm -f "$_PY_OUT"

# The edited files must still parse.
bash -n "$FORK_OUT/bin/hexciri-install-gaming-gpu-lib32" || die "bash -n failed on patched hexciri-install-gaming-gpu-lib32"
bash -n "$FORK_OUT/bin/hexciri-launch-battlenet" || die "bash -n failed on patched hexciri-launch-battlenet"
python3 -c "import json; json.load(open('$FORK_OUT/default/i18n/en/cli.json'))" || die "cli.json no longer parses as JSON after the gpu keys edit"
grep -q 'gpu.integratedActive' "$FORK_OUT/default/i18n/en/cli.json" || die "cli.json lost gpu.integratedActive"
grep -q 'Switch to Hybrid GPU in Trigger > Hardware' "$FORK_OUT/default/i18n/en/cli.json" || die "cli.json hint does not name the fork's Switch to Hybrid GPU row"

printf 'hybrid-gpu lib32 patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 144: nvidia-prime + installed-driver lib32 fallback + Integrated-mode hints (upstream #20588; 580xx keeps patch 100's AUR call)"
