#!/usr/bin/env bash
# Hexciri fork patch 145: enable nvidia-powerd Dynamic Boost on supported
# NVIDIA laptops (upstream #20937).
#
# What upstream does: install/hardware/nvidia.sh, after installing the
# driver, enables nvidia-powerd.service when the machine has a GSP
# driver, a battery, and the NVDA0820 ACPI NVPCF device (Dynamic Boost
# raises mobile RTX power ceilings above the firmware fallback, e.g.
# 95 W -> 175 W); a migration does the same for existing installs.
#
# Fork adaptations:
# - install/hardware/nvidia.sh is NOT copied into FORK_OUT (install/
#   only contributes helpers), and Hexciri installs its NVIDIA drivers
#   in install.sh itself, so the enable step lands in install.sh
#   instead, right after the patch 108 dracut step. Like that step it
#   sits outside the REAPPLY-guarded region, so it heals
#   already-installed machines on `hexciri update`, not just fresh
#   installs.
# - "GSP driver" here means the Turing+ install: nvidia-open,
#   nvidia-open-dkms, or the closed nvidia / nvidia-dkms. Pascal
#   (nvidia-580xx-*) has no GSP and is excluded, same as upstream's
#   has_gsp gate.
# - The battery check is inlined (a power_supply entry of type
#   Battery, scoped System or unscoped; Device-scoped batteries are
#   mice/keyboards), mirroring hexciri-battery-present, so the step
#   does not depend on /usr/share/hexciri/bin being on PATH at this
#   point in install.sh. HEXCIRI_POWER_SUPPLY_PATH overrides the
#   sysfs root (sim-only; unset in normal use).
# - No OMARCHY_PKG_QUEUE_FILE / OMARCHY_SERVICE_QUEUE_FILE mechanism
#   exists in the fork, so the step enables the service directly with
#   systemctl enable (not --now: the driver stack needs a reboot after
#   install anyway, and powerd starts at boot). Idempotent, and it
#   never dies the install: a failed enable only warns.
# - SKIPPED: migrations/1796052061.sh (the fork has no migrations/ dir
#   and no migrations runner; the unguarded install.sh step above is
#   the fork's equivalent for existing installs).
#
# Standalone: bash v2/patches/145-nvidia-powerd.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running prints "already present, skipping" and
#   changes nothing. This patch only edits INSTALLER_DIR/install.sh;
#   FORK_OUT is required by the patch contract but untouched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "145-nvidia-powerd.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "145-nvidia-powerd.sh: $1" >&2; exit 1; }

step "Enabling nvidia-powerd Dynamic Boost on supported NVIDIA laptops (upstream #20937)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 145 python edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _read(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except FileNotFoundError:
        _die("%s not found, cannot apply patch 145" % path)


def _write_atomic(path, s):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".patch145.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(s)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except OSError as e:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        _die("could not write %s atomically: %s" % (path, e))


_changed = []


def _once(s, marker, anchor, replacement, what):
    """Insert replacement at anchor (count must be exactly 1), unless
    marker is already present (idempotent re-run)."""
    if marker in s:
        print("%s: already present, skipping" % what)
        return s
    if s.count(anchor) != 1:
        _die("%s: anchor not found exactly once (count %d)" % (what, s.count(anchor)))
    _changed.append(what)
    return s.replace(anchor, replacement, 1)


# The block goes right after the patch 108 dracut step (unguarded, runs
# on every invocation) and before the Spicetify step. The anchor is the
# dracut block's closing unset/fi plus the Spicetify header, unique in
# install.sh. This edit is AFTER the fingerprint range (line 2465
# "# --- Apply fork patches"), so it never moves upstream_fingerprint().
inst_path = os.path.join(install_dir, "install.sh")
inst = _read(inst_path)
inst = _once(
    inst,
    "# --- nvidia-powerd Dynamic Boost (upstream #20937, patch 145) ---",
    "  unset _DRACUT_CONF_DIR _DRACUT_FIXED _dc\n"
    "fi\n"
    "\n"
    "# --- Spicetify needs write access to the Spotify bundle (2026-12-03) ---\n",
    "  unset _DRACUT_CONF_DIR _DRACUT_FIXED _dc\n"
    "fi\n"
    "\n"
    "# --- nvidia-powerd Dynamic Boost (upstream #20937, patch 145) ---\n"
    "# Dynamic Boost raises mobile RTX power ceilings above the firmware\n"
    "# fallback (e.g. 95 W -> 175 W); NVDA0820 is the ACPI NVPCF device it\n"
    "# talks to, so gating on it keeps nvidia-powerd off desktops and\n"
    "# unsupported laptops. GSP driver here means the Turing+ install\n"
    "# (nvidia-open/-dkms or closed nvidia/-dkms); Pascal 580xx has no GSP.\n"
    "# Runs on every invocation (fresh install and update), like the dracut\n"
    "# step above, because the driver install branches are skipped under\n"
    "# --re-apply. enable only (not --now): the driver stack needs a reboot\n"
    "# after install anyway, and powerd starts at boot.\n"
    "_powerd_battery=0\n"
    "for _ps in \"${HEXCIRI_POWER_SUPPLY_PATH:-/sys/class/power_supply}\"/*; do\n"
    "  [ -r \"$_ps/type\" ] || continue\n"
    "  [ \"$(cat \"$_ps/type\" 2>/dev/null)\" = \"Battery\" ] || continue\n"
    "  if [ -r \"$_ps/scope\" ] && [ \"$(cat \"$_ps/scope\" 2>/dev/null)\" = \"Device\" ]; then continue; fi\n"
    "  _powerd_battery=1; break\n"
    "done\n"
    "if [ \"$_powerd_battery\" = \"1\" ] && compgen -G \"/sys/bus/acpi/devices/NVDA0820:*\" >/dev/null && \\\n"
    "  [ -f /usr/lib/systemd/system/nvidia-powerd.service ] && \\\n"
    "  { pacman -Q nvidia-open >/dev/null 2>&1 || pacman -Q nvidia-open-dkms >/dev/null 2>&1 || pacman -Q nvidia >/dev/null 2>&1 || pacman -Q nvidia-dkms >/dev/null 2>&1; }; then\n"
    "  if sudo systemctl enable nvidia-powerd.service 2>/dev/null; then\n"
    "    info \"Enabled nvidia-powerd.service (Dynamic Boost on supported NVIDIA laptop)\"\n"
    "  else\n"
    "    warn \"could not enable nvidia-powerd.service, run by hand: sudo systemctl enable nvidia-powerd.service\"\n"
    "  fi\n"
    "fi\n"
    "unset _powerd_battery _ps\n"
    "\n"
    "# --- Spicetify needs write access to the Spotify bundle (2026-12-03) ---\n",
    "install.sh nvidia-powerd enable step",
)
if inst != _read(inst_path):
    _write_atomic(inst_path, inst)

for label in _changed:
    print("patched: %s" % label)
print("nvidia-powerd patch: %d file edits applied" % len(_changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$_PY_EDITS
rm -f "$_PY_OUT"

bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on patched install.sh"
grep -q 'nvidia-powerd.service' "$INSTALLER_DIR/install.sh" || die "install.sh lost the nvidia-powerd step"

printf 'nvidia-powerd patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 145: nvidia-powerd Dynamic Boost enabled on supported NVIDIA laptops (upstream #20937)"
