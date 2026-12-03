#!/usr/bin/env bash
# Hexciri fork patch 95: Wi-Fi power save ON for Intel Meteor Lake CNVi
# Wi-Fi 6E (AX211, PCI 8086:7e40). Port of upstream PR #20394.
#
# Upstream ships three pieces: a new install leaf
# install/hardware/intel/fix-ax211-wifi-powersave.sh, a one-line hook for
# it in install/hardware/all.sh, and a migration that runs the leaf on
# existing installs (plus the live NM reload and an `iw ... set
# power_save on` for the running session). None of those three files
# exists in the Hexciri fork, and they cannot be ported literally:
# - copy_subsets never copies install/hardware/ into FORK_OUT, and
#   nothing in the Hexciri installer ever runs install/hardware/all.sh
#   (hardware provisioning is the image-queue mechanism, not all.sh),
#   so a staged leaf + all.sh hook would be dead code that never runs.
# - The leaf calls `omarchy-hw-pci`, which is not in the fork's bin
#   allowlist and does not exist at runtime (it would fail with
#   command-not-found and the leaf would silently skip).
# - Hexciri does not ship upstream's global wifi-powersave disable
#   (etc/NetworkManager/conf.d/omarchy-wifi-powersave.conf is not
#   copied), so on Hexciri there is no global `wifi.powersave = 2` for
#   this override to punch a hole in; the conf below pins power save ON
#   for the AX211 explicitly instead, which also survives a
#   user/system-wide disable added later.
#
# So this patch ports the leaf's BEHAVIOR, not its files, into the one
# step that actually runs on both fresh installs and hexciri updates:
# patch 79's placement step in v2/install.sh (the patch 80 precedent).
# The block below is the leaf's sysfs scan rewritten inline (no hw-pci
# helper), writing /etc/NetworkManager/conf.d/
# zz-intel-ax211-wifi-powersave.conf with match-device scoped to the
# AX211 wireless interface(s) only, falling back to driver:iwlwifi
# when the driver has not bound net/* yet and no BE200/BE201/BE211 card
# (8086:272b/e440/a840) is co-present, and skipping entirely when a BE
# card is co-present and no interface is bound (the driver fallback
# would wrongly cover the BE card). On machines without an AX211 it
# does nothing at all. ~0.7 W saved, Package C10 unlocked, 6.4 ms avg /
# 8.7 ms max idle-link ping latency (upstream's numbers).
#
# Requires patch 79's placement section to already be present in
# v2/install.sh at apply time (apply.sh runs patches in numeric order,
# so 79 runs first). If the anchor is missing, this patch dies loudly
# rather than silently doing nothing.
#
# Idempotency: the conf is written only when its content differs from
# the live copy (cmp-skip), and the NM reload + live `iw` apply run
# only when the conf actually changed. A second run changes nothing
# and reloads nothing. A failed install or reload only warns, per the
# placement-step convention; a non-AX211 machine is a silent skip.
#
# Test hooks: HEXCIRI_PCI_DEVICES_PATH overrides /sys/bus/pci/devices
# (upstream's OMARCHY_PCI_DEVICES_PATH, renamed), HEXCIRI_SYSROOT
# prefixes the /etc destination (the placement step's own hook, used
# by the patch sim's fake root). Both are unset in normal use.
#
# Standalone: bash v2/patches/95-ax211-wifi-powersave.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "95-ax211-wifi-powersave.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "95-ax211-wifi-powersave.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. Add the AX211 block to the placement step in v2/install.sh ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern).
step "Adding AX211 Wi-Fi power save to the placement step"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 95 install.sh edit failed"; }
import sys

repo = sys.argv[1]
installer = repo + "/v2/install.sh"

MARKER = "# --- Patch 95: Intel AX211 (Meteor Lake) Wi-Fi power save ---"
# The last line of patch 79's placement section, by shape: the one line
# starting with "unset _SYSROOT" whose flag list ends with _OOMD_RESTART.
# It occurs exactly once after 79 runs (and zero times before it, so a
# missing anchor dies with "patch 79 not applied" instead of editing
# blind). Anchored by shape, not exact text (revised 2026-11-28, same
# treatment as revised patch 86): patch 81 inserts _HWP_CHANGED into the
# line and patch 91 appends _LOWMEM_* flags to it, so the exact pre-81
# text no longer occurs once either of them has run.


def _unset_lines(text):
    return [ln for ln in text.splitlines()
            if ln.startswith("unset _SYSROOT") and "_OOMD_RESTART" in ln]

NEW_BLOCK = r'''# --- Patch 95: Intel AX211 (Meteor Lake) Wi-Fi power save ---
# Port of upstream PR #20394 (leaf + migration behavior, not its files:
# the fork carries no install/hardware/ tree and no omarchy-hw-pci
# helper, so the leaf's sysfs scan is inline here and the placement
# step is the vehicle that runs on fresh installs and hexciri updates).
# Writes /etc/NetworkManager/conf.d/zz-intel-ax211-wifi-powersave.conf
# with wifi.powersave = 3 scoped by match-device to the AX211 wireless
# interface(s) only (PCI 8086:7e40). Hexciri ships no global
# wifi.powersave disable, so this pins power save ON for the AX211
# explicitly: ~0.7 W saved, Package C10 unlocked, 6.4 ms avg / 8.7 ms
# max idle-link ping latency (upstream's numbers). Skips entirely when
# no AX211 is present, and never falls back to driver:iwlwifi when a
# BE200/BE201/BE211 card (8086:272b/e440/a840) is co-present (the
# fallback would wrongly cover the BE card, whose firmware drops links
# when it naps). Best-effort like the restarts above: a failed install
# or reload only warns, it never aborts the update.
_hexciri_ax211_wifi_powersave() {
  local pci_path="${HEXCIRI_PCI_DEVICES_PATH:-/sys/bus/pci/devices}"
  local conf_dir="$_SYSROOT/etc/NetworkManager/conf.d"
  local conf_file="$conf_dir/zz-intel-ax211-wifi-powersave.conf"
  local device vendor dev_id net_dir match_spec tmp_conf
  local found_ax211=0 found_be=0 conf_changed=0
  local -a ax211_match=() ax211_ifaces=()

  shopt -s nullglob
  for device in "$pci_path"/*; do
    [[ -r $device/vendor && -r $device/device ]] || continue
    vendor=$(<"$device/vendor")
    dev_id=$(<"$device/device")
    case "${vendor,,}:${dev_id,,}" in
      0x8086:0x7e40)
        found_ax211=1
        for net_dir in "$device"/net/*; do
          [[ -d $net_dir/wireless ]] || continue
          ax211_match+=("interface-name:=$(basename "$net_dir")")
          ax211_ifaces+=("$(basename "$net_dir")")
        done
        ;;
      0x8086:0x272b|0x8086:0xe440|0x8086:0xa840)
        found_be=1
        ;;
    esac
  done
  shopt -u nullglob

  (( found_ax211 == 1 )) || return 0
  if (( ${#ax211_match[@]} > 0 )); then
    match_spec=$(IFS=,; printf '%s' "${ax211_match[*]}")
  elif (( found_be == 0 )); then
    # Early first-boot provisioning before iwlwifi binds net/*: match
    # only iwlwifi when no Intel Wi-Fi 7 (BE200/BE201/BE211) adapter
    # is present.
    match_spec="driver:iwlwifi"
  else
    return 0
  fi

  tmp_conf="$(mktemp)"
  printf '%s\n' \
    '# Hexciri: Wi-Fi power save ON for Intel Meteor Lake CNVi Wi-Fi 6E (AX211):' \
    '# unlocks Package C10 and saves ~0.7 W on 6 GHz 160 MHz with 6.4 ms avg / 8.7 ms max' \
    '# idle-link ping latency. Scoped to the AX211 interface(s) only, so any other' \
    '# adapter keeps whatever power-save policy applies to it.' \
    '[connection-intel-ax211-wifi-powersave]' \
    "match-device=$match_spec" \
    'wifi.powersave = 3' \
    >"$tmp_conf"
  if [ -f "$conf_file" ] && cmp -s "$tmp_conf" "$conf_file"; then
    rm -f "$tmp_conf"
  elif sudo install -Dm644 "$tmp_conf" "$conf_file"; then
    rm -f "$tmp_conf"
    info "Installed: $conf_file (AX211 Wi-Fi power save on, ~0.7 W, Package C10)"
    conf_changed=1
  else
    rm -f "$tmp_conf"
    warn "could not install $conf_file"
    return 0
  fi

  # NetworkManager only applies wifi.powersave when a connection
  # activates, so when the conf changed also enable it directly for
  # the running session on the matching 8086:7e40 device, unless its
  # active profile explicitly overrides 802-11-wireless.powersave
  # (1=ignore, 2=disable). Gated on the conf change: a second run
  # reloads nothing.
  if (( conf_changed == 1 )); then
    if command -v nmcli >/dev/null 2>&1; then
      sudo nmcli general reload conf >/dev/null 2>&1 || warn "could not reload NetworkManager, the AX211 power-save conf applies at the next connection activation"
    fi
    if command -v iw >/dev/null 2>&1; then
      for _iface in "${ax211_ifaces[@]}"; do
        _uuid=""
        if command -v nmcli >/dev/null 2>&1; then
          _uuid=$(nmcli -g GENERAL.CON-UUID dev show "$_iface" 2>/dev/null || true)
        fi
        _powersave=""
        if [[ -n $_uuid && $_uuid != "--" ]] && command -v nmcli >/dev/null 2>&1; then
          if ! _powersave=$(nmcli -g 802-11-wireless.powersave con show uuid "$_uuid" 2>/dev/null); then
            continue
          fi
        fi
        if [[ -z $_powersave || $_powersave == 0* || $_powersave == 3* || $_powersave == "default" || $_powersave == "enable" ]]; then
          sudo iw dev "$_iface" set power_save on 2>/dev/null || true
        fi
      done
      unset _iface _uuid _powersave
    fi
  fi
}
_hexciri_ax211_wifi_powersave
unset -f _hexciri_ax211_wifi_powersave
# --- end patch 95 ---'''

PLACEMENT_MARKER = "# --- Place staged system configs (patches 38, 39, 48, 55, 62, 63, 64, 65) ---"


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


def _validate(text, where):
    if text.count(MARKER) != 1:
        _die('patch 95 marker occurs %d times in %s, want exactly 1' % (text.count(MARKER), where))
    if len(_unset_lines(text)) != 1:
        _die('placement-step unset line occurs %d times in %s, want exactly 1' % (len(_unset_lines(text)), where))
    if text.count(PLACEMENT_MARKER) != 1:
        _die('placement-step marker occurs %d times in %s, want exactly 1' % (text.count(PLACEMENT_MARKER), where))
    for needle in ("zz-intel-ax211-wifi-powersave.conf",
                   "HEXCIRI_PCI_DEVICES_PATH",
                   "0x8086:0x7e40",
                   "driver:iwlwifi",
                   "wifi.powersave = 3",
                   "set power_save on"):
        if needle not in text:
            _die('patched install.sh lacks %r (%s)' % (needle, where))


try:
    with open(installer) as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in repo, cannot add the AX211 block" % installer)

if MARKER in raw:
    print("install.sh AX211 Wi-Fi power save already present, skipping")
else:
    _unset = _unset_lines(raw)
    if len(_unset) != 1:
        _die('placement-step unset line occurs %d times, want exactly 1 (patch 79 placement step not applied?)' % len(_unset))
    raw = raw.replace(_unset[0] + "\n", NEW_BLOCK + "\n" + _unset[0] + "\n", 1)
    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited install.sh on disk.
    _validate(raw, "edited text (not yet written)")
    _write_atomic(installer, raw)
    print("patched: install.sh placement step now enables AX211 Wi-Fi power save (patch 95)")

# --- final on-disk validation: the block must be present exactly once, the section intact ---
with open(installer) as f:
    raw = f.read()
_validate(raw, "v2/install.sh on disk")
print("install.sh edit verified (AX211 block present once, placement section intact)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. The edited installer must still parse ---
bash -n "$HEXCIRI_REPO_ROOT/v2/install.sh" || die "v2/install.sh fails bash -n after the AX211 edit"

printf 'ax211 wifi powersave patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 95: placement step now enables AX211 Wi-Fi power save (PR #20394 behavior, no install/hardware tree in the fork)"
