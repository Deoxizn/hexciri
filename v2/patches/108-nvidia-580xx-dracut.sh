#!/usr/bin/env bash
# Hexciri fork patch 108: Pascal / nvidia-580xx boots with nouveau bound
# to the GPU, so the NVIDIA driver never loads.
#
# Root cause (diagnosed live 2026-12-03 on Kitten's PC, GTX 1080 Ti,
# Pascal): the correct driver is installed (nvidia-580xx-dkms
# 580.196.07 + nvidia-580xx-utils, built for the running kernel), but
# /etc/dracut.conf.d/eos_nvidia_580xx.conf contains
# `force_drivers+=" nouveau "`, written by eos-hwtool 1.9, whose
# nvidia_580xx profile incorrectly uses the nouveau dracut config.
# Dracut force-loads nouveau into the initramfs, nouveau grabs the GPU
# at boot, and the NVIDIA module then refuses to bind (NVRM: GPU
# already bound to nouveau, No NVIDIA devices probed), so nvidia-smi
# cannot communicate with the driver and there is no /dev/nvidia*.
# Secure Boot is disabled, so it is not a signing issue. The
# nvidia-580xx-utils blacklist in /usr/lib/modprobe.d/ cannot help:
# dracut loads nouveau before it. 580xx proprietary is the correct
# branch for Pascal; do NOT switch to nvidia-open (open modules only
# support Turing and newer).
#
# The Pascal branch in v2/install.sh (around line 1134) installs the
# 580xx driver but never touches the dracut config, so every fresh
# Pascal install inherits the broken eos-hwtool conf.
#
# Fix (this patch, install.sh only): a step that runs on every
# invocation, fresh install and update, and only acts when the 580xx
# driver is installed and a dracut conf force-loads nouveau. It backs
# each touched file up once (.bak, never overwritten), rewrites the
# force line to the nvidia modules, adds the nouveau omit, and rebuilds
# the initramfs once (dracut-rebuild, falling back to
# reinstall-kernels). Idempotent, and it never dies the install:
# failures warn and the rest still lands.
#
# Placement: the step sits OUTSIDE the REAPPLY-guarded region, right
# after the Settings step, NOT in the Pascal branch. The Pascal branch
# is skipped under --re-apply (it is inside the guard that starts at
# line 574), and the fix must also heal already-installed Pascal
# machines on `hexciri update`. A pointer comment is added to the
# Pascal branch so nobody "fixes" the placement by moving the step
# into it. The gate is `pacman -Q nvidia-580xx-dkms`, not the GPU
# model and not a hostname, so Turing/nvidia-open systems are
# untouched. The conf dir is overridable via HEXCIRI_DRACUT_CONF_DIR
# (default /etc/dracut.conf.d) as a testing seam, following the
# HEXCIRI_MSDM_PATH / HEXCIRI_HP_LOGO_SRC convention.
#
# Standalone: bash v2/patches/108-nvidia-580xx-dracut.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A missing anchor dies loudly.
#
# Patch 108 touches no fork files: its edits target v2/install.sh in
# the repo tree only. FORK_OUT is required by the patch contract only
# and is never read here. The install.sh write is atomic (patch 105):
# temp file in the same dir + fsync + os.replace, mode preserved.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "108-nvidia-580xx-dracut.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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

# --- 1. Dracut step: insert after the Settings step (unguarded region) ---
# --- 2. Pointer comment in the Pascal branch ---
step "Patch 108: Nvidia 580xx dracut config must not force-load nouveau"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 108 install.sh edit failed"; }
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

NEW_STEP = '''# --- Nvidia 580xx dracut config (Pascal, patch 108) ---
# eos-hwtool 1.9 writes /etc/dracut.conf.d/eos_nvidia_580xx.conf with
# `force_drivers+=" nouveau "` for its nvidia_580xx profile, which is
# wrong: dracut force-loads nouveau into the initramfs, nouveau grabs
# the GPU at boot, and the NVIDIA module then refuses to bind (NVRM:
# GPU already bound to nouveau, No NVIDIA devices probed), so
# nvidia-smi cannot communicate with the driver and there is no
# /dev/nvidia*. The nvidia-580xx-utils blacklist in
# /usr/lib/modprobe.d/ cannot help: dracut loads nouveau before it.
# This step runs on every invocation (fresh install and update): it
# sits outside the REAPPLY-guarded region, like the Settings step
# above, because the Pascal branch that installs the driver is skipped
# under --re-apply and the fix must also heal already-installed
# machines. It only acts when the 580xx driver is installed and a
# dracut conf force-loads nouveau, so Turing/nvidia-open systems are
# untouched. It backs each touched file up once (.bak, never
# overwritten), rewrites the force line to the nvidia modules, adds
# the nouveau omit, and rebuilds the initramfs once. Idempotent, and
# it never dies the install: failures warn and the rest still lands.
step "Checking Nvidia 580xx dracut config (nouveau must not be force-loaded)"
if pacman -Q nvidia-580xx-dkms >/dev/null 2>&1; then
  _DRACUT_CONF_DIR="${HEXCIRI_DRACUT_CONF_DIR:-/etc/dracut.conf.d}"
  _DRACUT_FIXED=0
  for _dc in "$_DRACUT_CONF_DIR"/*.conf; do
    [ -f "$_dc" ] || continue
    grep -q 'force_drivers.*nouveau' "$_dc" || continue
    if [ ! -f "$_dc.bak" ]; then
      sudo cp "$_dc" "$_dc.bak" 2>/dev/null || warn "  dracut: could not back up $_dc, leaving it alone"
      [ -f "$_dc.bak" ] || continue
    fi
    if sudo sed -i 's|^force_drivers+="[^"]*nouveau[^"]*"|force_drivers+=" nvidia nvidia_modeset nvidia_uvm nvidia_drm "|' "$_dc" 2>/dev/null && ! grep -q 'force_drivers.*nouveau' "$_dc" && grep -q 'force_drivers.*nvidia' "$_dc"; then
      if ! grep -q 'omit_drivers.*nouveau' "$_dc"; then
        echo 'omit_drivers+=" nouveau "' | sudo tee -a "$_dc" >/dev/null 2>&1 || warn "  dracut: could not add nouveau omit to $_dc"
      fi
      info "  dracut: $_dc now forces nvidia modules and omits nouveau"
      _DRACUT_FIXED=1
    else
      warn "  dracut: could not rewrite $_dc, leaving it alone (check the file by hand)"
    fi
  done
  if [ "$_DRACUT_FIXED" = "1" ]; then
    if sudo dracut-rebuild >/dev/null 2>&1; then
      info "  dracut: initramfs rebuilt (dracut-rebuild)"
    elif sudo reinstall-kernels >/dev/null 2>&1; then
      info "  dracut: initramfs rebuilt (reinstall-kernels fallback)"
    else
      warn "  dracut: initramfs rebuild failed (dracut-rebuild and reinstall-kernels both failed); run one by hand and reboot"
    fi
  fi
  unset _DRACUT_CONF_DIR _DRACUT_FIXED _dc
fi

'''

OLD_ANCHOR_1 = '''unset SETTINGS_PLUGIN_ID SETTINGS_PLUGIN_DIR SETTINGS_PLUGIN_URL _HEXCIRI_CLI _HEXCIRI_VALIDATE

# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---'''

NEW_ANCHOR_1 = '''unset SETTINGS_PLUGIN_ID SETTINGS_PLUGIN_DIR SETTINGS_PLUGIN_URL _HEXCIRI_CLI _HEXCIRI_VALIDATE

''' + NEW_STEP + '''# --- Nyxiri plugins, nyx branch (2026-11-24, Devi) ---'''

OLD_ANCHOR_2 = '''    step "Nvidia Pascal detected (GTX 1080 Ti, 10xx path). Installing nvidia-580xx from AUR."
    warn "Pascal is legacy. nvidia-580xx is the legacy branch, end of support is coming. Do NOT install nvidia-open on this card."'''

NEW_ANCHOR_2 = '''    step "Nvidia Pascal detected (GTX 1080 Ti, 10xx path). Installing nvidia-580xx from AUR."
    warn "Pascal is legacy. nvidia-580xx is the legacy branch, end of support is coming. Do NOT install nvidia-open on this card."
    # Note (patch 108): the dracut nouveau fix is NOT here. This branch
    # is skipped under --re-apply, and the fix must also heal
    # already-installed machines on `hexciri update`, so it lives in the
    # unguarded step after the Settings step below.'''

MARKER_1 = "# --- Nvidia 580xx dracut config (Pascal, patch 108) ---"
MARKER_2 = "# Note (patch 108): the dracut nouveau fix is NOT here."

with open(installer) as _f:
    raw = _f.read()

changed = False
if MARKER_1 in raw:
    if OLD_ANCHOR_1 in raw:
        raise SystemExit("patch 108: dracut step marker present but anchor 1 still present, refusing to guess")
    print("already present, skipping (dracut step)")
else:
    if raw.count(OLD_ANCHOR_1) != 1:
        raise SystemExit("patch 108: settings-step anchor occurs %d times, want exactly 1" % raw.count(OLD_ANCHOR_1))
    raw = raw.replace(OLD_ANCHOR_1, NEW_ANCHOR_1, 1)
    if raw.count(MARKER_1) != 1:
        raise SystemExit("patch 108: dracut step marker occurs %d times after edit, want exactly 1" % raw.count(MARKER_1))
    changed = True
    print("patched: dracut step inserted after Settings step")

if MARKER_2 in raw:
    # No "old still present" guard here: NEW_ANCHOR_2 is OLD_ANCHOR_2
    # plus an appended comment, so the old anchor is a substring of
    # the new text by design and stays present after the edit. The
    # marker alone is the applied-state signal.
    print("already present, skipping (Pascal pointer)")
else:
    if raw.count(OLD_ANCHOR_2) != 1:
        raise SystemExit("patch 108: Pascal branch anchor occurs %d times, want exactly 1" % raw.count(OLD_ANCHOR_2))
    raw = raw.replace(OLD_ANCHOR_2, NEW_ANCHOR_2, 1)
    if raw.count(MARKER_2) != 1:
        raise SystemExit("patch 108: Pascal pointer marker occurs %d times after edit, want exactly 1" % raw.count(MARKER_2))
    changed = True
    print("patched: Pascal pointer comment added")

if changed:
    _write_atomic(installer, raw)
PY
rm -f "$_PY_OUT"
info "Patch 108: Nvidia 580xx dracut config must not force-load nouveau"
