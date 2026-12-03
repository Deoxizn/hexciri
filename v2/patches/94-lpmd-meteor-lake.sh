#!/usr/bin/env bash
# Hexciri fork patch 94: intel-lpmd Meteor Lake WLT profile (upstream
# PR #20393, Devi 2026-11-28 re-triage).
# Upstream: https://github.com/omacom/omarchy/pull/20393
# Verified against the PR's actual .diff (2026-11-28) and the live fork
# files: pin tarball 94a8c3c + install.sh rename map + patch 90 applied
# (this patch sims chained after 90; both touch lpmd.sh, in that order).
#
# What the PR has, and what the fork takes:
#   1. etc/intel_lpmd/omarchy-mtl.xml (new) -> PORTED below as
#      etc/intel_lpmd/hexciri-mtl.xml, staged under FORK_OUT/etc/
#      from an embedded copy. Static Meteor Lake WLT Proxy profile,
#      CPU model 170 only; inert unless intel_lpmd is passed it via
#      -c. Model 172 (Meteor Lake-S desktop) has no upstream WLT
#      Proxy profile and is untouched.
#   2. install/hardware/intel/lpmd.sh drop-in -> PORTED below: on
#      model 170 only, lpmd.sh writes
#      /etc/systemd/system/intel_lpmd.service.d/10-hexciri-mtl.conf
#      pointing ExecStart at the xml (flags mirror upstream
#      intel_lpmd.service: --systemd --dbus-enable). The drop-in
#      lives outside the package, so package upgrades never
#      overwrite it, and all TDP SKUs use it.
#   3. default/settings-runtime-profile doc comment -> SKIPPED, the
#      same call patches 63/64/65 made: that file is omarchy-settings
#      (not in FORK_OUT), and the fork carries no copy to annotate.
#   4. migrations/1795775400.sh -> PORTED below as a placement-step
#      block in install.sh (patch 72's pattern: the fork has no
#      migrations/ dir and no migrations runner). The upstream
#      migration pends with exit 75 until the config lands; the fork
#      equivalent cannot pend at patch time, because the xml only
#      lands during the placement step that runs AFTER the patches,
#      in the same update. So the migration lives in the placement
#      step itself, after the xml is placed: on an Intel laptop with
#      a battery and CPU model 170 it makes sure intel-lpmd is
#      installed and enabled, writes the drop-in when it differs,
#      and reloads + try-restarts the daemon unless the running
#      daemon already uses the config (upstream's own convergence
#      check, ported verbatim in shape). Fresh installs get the
#      drop-in from lpmd.sh itself the first time it runs.
#
# Placement step (patch 79): the step enumerates staged files with
# an EXPLICIT list of place_staged_system_file calls, no glob, so
# this patch adds its own block to install.sh after 79's section
# (inside the same fork + placement guard, before the guard fi),
# using the place_staged_system_file helper 79 defined. It does NOT
# touch 79's marker line, so 79's re-run still sees its marker and
# skips. The drop-in content in the placement block is verified at
# patch time against the staged lpmd.sh block, so the two copies
# cannot drift silently.
#
# Sequence: AFTER patch 90. Patch 90 stages lpmd.sh (copy_subsets
# never copies install/hardware); this patch dies if lpmd.sh is
# missing, and edits the post-90 content.
#
# Standalone: bash v2/patches/94-lpmd-meteor-lake.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. HEXCIRI_SYSROOT,
#   HEXCIRI_CPUINFO_PATH and HEXCIRI_POWER_SUPPLY_PATH are test
#   hooks for the placement block (sims only). Idempotent, per file:
#   re-running on an already-patched tree prints "already present,
#   skipping" and changes nothing, and a tree where only SOME files
#   are done applies just the missing ones. The old all-or-nothing
#   guard died on a mixed state, and a mixed state is the NORMAL
#   result of one `hexciri update`: if the --re-apply run fails after
#   this patch (for any reason), the updater falls through to a full
#   installer re-run, which re-applies the patches onto a FRESH
#   FORK_OUT (lpmd.sh and the xml unpatched) while the checkout's
#   v2/install.sh already carries this patch's block from the first
#   run (git pull preserves local edits to install.sh, which no
#   incoming commit touches). That is lpmd.sh done=0, xml done=0,
#   install.sh done=1: not a corrupt tree, the second invocation.
#   Each section below therefore skips what is already done and only
#   dies when its own file is genuinely unrecognizable (anchor
#   missing, validation failing).
#
# Syntax check note: the staged xml is validated by python
# xml.etree (well-formed + the model-170 States block); the staged
# lpmd.sh and the edited install.sh get bash -n.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "94-lpmd-meteor-lake.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "94-lpmd-meteor-lake.sh: $1" >&2; exit 1; }
CHANGED=0

LPmd="$FORK_OUT/install/hardware/intel/lpmd.sh"
XML="$FORK_OUT/etc/intel_lpmd/hexciri-mtl.xml"
INSTALLER="$HEXCIRI_REPO_ROOT/v2/install.sh"
MARKER94='# --- Intel-LPMD Meteor Lake WLT (patch 94) ---'

[ -f "$LPmd" ] || die "install/hardware/intel/lpmd.sh not found in fork tree (patch 90 stages it; refusing to run 94 without 90)"

# --- 0. Idempotency: all three edits present means a re-run ---
_LPMD_DONE=0
grep -q '10-hexciri-mtl.conf' "$LPmd" 2>/dev/null && _LPMD_DONE=1
_XML_DONE=0
[ -f "$XML" ] && grep -q '<CPUModel> 170 </CPUModel>' "$XML" 2>/dev/null && _XML_DONE=1
_INSTALL_DONE=0
[ -f "$INSTALLER" ] && grep -qF "$MARKER94" "$INSTALLER" 2>/dev/null && _INSTALL_DONE=1
if [ "$_LPMD_DONE" = "1" ] && [ "$_XML_DONE" = "1" ] && [ "$_INSTALL_DONE" = "1" ]; then
  printf 'lpmd meteor lake patch: already present, skipping\n' >>"$_patch_log"
  printf 'lpmd meteor lake patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
  info "  patch 94: intel-lpmd Meteor Lake WLT already present, nothing to do"
  exit 0
fi
# No mixed-state die: a partially-done tree is the normal second
# invocation of one update (see the header note), so sections 1-3
# below each skip what is already done and apply what is missing.
# A file in a genuinely unrecognizable state still dies in its own
# section (anchor missing, XML invalid, install.sh validation
# failing), never silently.

# --- 1. lpmd.sh: model-170 drop-in (chained after patch 90) ---
# Per-file skip: on the second invocation of one update lpmd.sh is
# fresh (FORK_OUT rebuilt) while install.sh already carries the
# block, so only edit when the drop-in is missing. The python below
# would die on an already-edited tail (its anchor is gone after the
# edit), so it must never re-run on a done file.
if [ "$_LPMD_DONE" = "0" ]; then
step "Adding Meteor Lake WLT drop-in to install/hardware/intel/lpmd.sh"
_PY_OUT="$(mktemp)"
python3 - "$LPmd" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 94 lpmd.sh edit failed"; }
import sys


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


path = sys.argv[1]
with open(path) as f:
    text = f.read()
old = ('      sudo systemctl enable intel_lpmd.service\n'
       '    fi\n'
       '  fi\n'
       'fi\n')
if text.count(old) != 1:
    _die('lpmd.sh tail anchor occurs %d times, want exactly 1 (is patch 90 applied?)' % text.count(old))
new = ('      sudo systemctl enable intel_lpmd.service\n'
       '    fi\n'
       '\n'
       '    # Upstream intel-lpmd ships Meteor Lake-L/P/U/H (F6_M170) disabled by default\n'
       '    # (BalancedDef=-1, PowersaverDef=-1); model 172 (Meteor Lake-S) has no F6_M172\n'
       '    # upstream WLT Proxy profile and is left untouched. Point intel_lpmd at\n'
       '    # /etc/intel_lpmd/hexciri-mtl.xml (Mode=-1, BalancedDef=0, PowersaverDef=0)\n'
       '    # via -c so package upgrades never overwrite it and all TDP SKUs use it.\n'
       '    # Flags mirror upstream intel_lpmd.service (--systemd --dbus-enable).\n'
       '    if [[ $cpu_model == "170" ]]; then\n'
       '      mkdir -p /etc/systemd/system/intel_lpmd.service.d\n'
       "      cat >/etc/systemd/system/intel_lpmd.service.d/10-hexciri-mtl.conf <<'CONF'\n"
       '[Service]\n'
       'ExecStart=\n'
       'ExecStart=/usr/bin/intel_lpmd --systemd --dbus-enable -c /etc/intel_lpmd/hexciri-mtl.xml\n'
       'CONF\n'
       '    fi\n'
       '  fi\n'
       'fi\n')
text = text.replace(old, new, 1)
if text.count('10-hexciri-mtl.conf') != 1:
    _die('patched lpmd.sh has 10-hexciri-mtl.conf %d times, want exactly 1 (heredoc target)' % text.count('10-hexciri-mtl.conf'))
if 'omarchy-' in text or 'OMARCHY_' in text or 'omarchy-mtl' in text:
    _die('patched lpmd.sh still carries an upstream omarchy name')
with open(path, "w") as f:
    f.write(text)
print("patched: install/hardware/intel/lpmd.sh Meteor Lake WLT drop-in added")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"
else
  printf 'install/hardware/intel/lpmd.sh Meteor Lake drop-in already present, skipping\n' >>"$_patch_log"
fi
bash -n "$LPmd" || die "bash -n failed on install/hardware/intel/lpmd.sh"

# --- 2. Stage etc/intel_lpmd/hexciri-mtl.xml ---
# Per-file skip: the xml is fully owned by this patch (staged from
# the embedded copy below), so a present-but-wrong file is simply
# overwritten by the staging; a good copy is left alone and only
# validated. Validation below runs on either path.
if [ "$_XML_DONE" = "0" ]; then
step "Staging etc/intel_lpmd/hexciri-mtl.xml (Meteor Lake WLT Proxy profile)"
mkdir -p "$(dirname "$XML")"
cat >"$XML" <<'XML_EOF'
<?xml version="1.0"?>

<!--
Hexciri configuration for Intel Energy Optimizer (LPMD) on Meteor Lake (F6_M170).
Enables WLT Proxy dynamic EPP/EPB switching in Balanced and Power-saver modes
without cgroup cpuset confinement (Mode=-1). Inert unless passed via -c.
-->

<Configuration>
  <lp_mode_cpus></lp_mode_cpus>
  <Mode>-1</Mode>
  <PerformanceDef>-1</PerformanceDef>
  <BalancedDef>0</BalancedDef>
  <PowersaverDef>0</PowersaverDef>
  <HfiLpmEnable>0</HfiLpmEnable>
  <WLTHintEnable>1</WLTHintEnable>
  <WLTProxyEnable>1</WLTProxyEnable>
  <HfiSuvEnable>0</HfiSuvEnable>
  <util_entry_threshold></util_entry_threshold>
  <util_exit_threshold></util_exit_threshold>
  <EntryDelayMS>0</EntryDelayMS>
  <ExitDelayMS>0</ExitDelayMS>
  <EntryHystMS>0</EntryHystMS>
  <ExitHystMS>0</ExitHystMS>
  <IgnoreITMT>0</IgnoreITMT>
  <IntelPstateMode>0</IntelPstateMode>

  <States>
    <CPUFamily> 6 </CPUFamily>
    <CPUModel> 170 </CPUModel>
    <CPUConfig> * </CPUConfig>
    <State>
      <ID> 1 </ID>
      <Name> WLT_IDLE </Name>
      <WLTType> 0 </WLTType>
      <EPP> 255 </EPP>
      <EPB> 15 </EPB>
      <MinPollInterval>2000</MinPollInterval>
      <ITMTState> -1 </ITMTState>
      <IRQMigrate> -1 </IRQMigrate>
    </State>
    <State>
      <ID> 2 </ID>
      <Name> WLT_BATTERY_LIFE </Name>
      <WLTType> 1 </WLTType>
      <EPP> 178 </EPP>
      <EPB> 6 </EPB>
      <MinPollInterval>2000</MinPollInterval>
      <ITMTState> -1 </ITMTState>
      <IRQMigrate> -1 </IRQMigrate>
    </State>
    <State>
      <ID> 3 </ID>
      <Name> WLT_SUSTAINED </Name>
      <WLTType> 2 </WLTType>
      <EPP> 64 </EPP>
      <EPB> 6 </EPB>
      <MinPollInterval>2000</MinPollInterval>
      <ITMTState> -1 </ITMTState>
      <IRQMigrate> -1 </IRQMigrate>
    </State>
    <State>
      <ID> 4 </ID>
      <Name> WLT_BURSTY </Name>
      <WLTType> 3 </WLTType>
      <EPP> 64 </EPP>
      <EPB> 4 </EPB>
      <MinPollInterval>2000</MinPollInterval>
      <ITMTState> -1 </ITMTState>
      <IRQMigrate> -1 </IRQMigrate>
    </State>
  </States>
</Configuration>
XML_EOF
printf 'patched: etc/intel_lpmd/hexciri-mtl.xml staged\n' >>"$_patch_log"
CHANGED=$((CHANGED + 1))
else
  printf 'etc/intel_lpmd/hexciri-mtl.xml already present, skipping\n' >>"$_patch_log"
fi
python3 - "$XML" <<'PY' || die "etc/intel_lpmd/hexciri-mtl.xml is not well-formed XML"
import sys
import xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
states = root.find("States")
assert states is not None, "no <States> in hexciri-mtl.xml"
assert states.findtext("CPUFamily").strip() == "6", "CPUFamily is not 6"
assert states.findtext("CPUModel").strip() == "170", "CPUModel is not 170"
assert root.findtext("WLTProxyEnable").strip() == "1", "WLTProxyEnable is not 1"
assert len(states.findall("State")) == 4, "want exactly 4 WLT states"
print("hexciri-mtl.xml parses: Meteor Lake model 170, WLT proxy on, 4 states")
PY

# --- 3. Placement-step block in install.sh (migration equivalent) ---
# Runs after patch 79's section, inside the same fork + placement
# guard, before the guard fi. The xml is placed first (inert on its
# own); the rest only fires on Intel + battery + CPU model 170.
step "Adding Meteor Lake WLT placement + migration block to v2/install.sh"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 94 install.sh edit failed"; }
import sys

repo = sys.argv[1]
installer = repo + "/v2/install.sh"

MARKER = "# --- Intel-LPMD Meteor Lake WLT (patch 94) ---"
GUARD = 'fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)'
PASSLINE = 'info "PASS: placement verified"'

NEW_SECTION = r'''# --- Intel-LPMD Meteor Lake WLT (patch 94) ---
# Patch 94 stages etc/intel_lpmd/hexciri-mtl.xml (Meteor Lake WLT Proxy
# profile, CPU model 170 only) and extends install/hardware/intel/lpmd.sh
# to point intel_lpmd at it via -c. The xml does nothing until it is
# placed here, and the drop-in below is what makes the running daemon
# use it on existing installs (fresh installs get it from lpmd.sh
# itself the first time it runs). Model 172 (Meteor Lake-S desktop)
# has no upstream WLT Proxy profile and is left untouched.
#
# This block is the migration equivalent of upstream
# migrations/1795775400.sh (the fork has no migrations runner). The
# upstream migration pends with exit 75 until the config lands; here
# the config lands in the place call just above, in the same update,
# so there is nothing to pend on. The rest only fires on an Intel
# laptop with a battery and CPU model 170: it makes sure intel-lpmd
# is installed and enabled, writes the drop-in when its content
# differs, and reloads + try-restarts the daemon unless the running
# daemon already uses the config (upstream's own convergence check).
# Idempotency: the xml installs only when its content differs
# (place_staged_system_file cmp-skip), the drop-in is written only
# when its content differs, and the daemon is reloaded/restarted
# only when it is not already converged.
#
# Test hooks (defaults are the live paths): HEXCIRI_SYSROOT prefixes
# every absolute system destination (DESTDIR-style, used by the patch
# sim's fake root), HEXCIRI_CPUINFO_PATH and
# HEXCIRI_POWER_SUPPLY_PATH override /proc/cpuinfo and
# /sys/class/power_supply (sims only). Both are unset in normal use.
step "Placing intel-lpmd Meteor Lake config (patch 94)"
sudo -v 2>/dev/null || warn "sudo timestamp refresh failed, the Meteor Lake drop-in install may be refused (re-run hexciri update)"
_MTL_SYSROOT="${HEXCIRI_SYSROOT:-}"
_MTL_CPUINFO="${HEXCIRI_CPUINFO_PATH:-/proc/cpuinfo}"
_MTL_POWER_SUPPLY="${HEXCIRI_POWER_SUPPLY_PATH:-/sys/class/power_supply}"
_MTL_CONFIG="$_MTL_SYSROOT/etc/intel_lpmd/hexciri-mtl.xml"
_MTL_DROPIN_DIR="$_MTL_SYSROOT/etc/systemd/system/intel_lpmd.service.d"
_MTL_DROPIN="$_MTL_DROPIN_DIR/10-hexciri-mtl.conf"
_MTL_DROPIN_CONTENT='[Service]
ExecStart=
ExecStart=/usr/bin/intel_lpmd --systemd --dbus-enable -c /etc/intel_lpmd/hexciri-mtl.xml'
place_staged_system_file "etc/intel_lpmd/hexciri-mtl.xml" "$_MTL_CONFIG" 644
_MTL_CPU_MODEL="$(grep -m1 '^model\s*:' "$_MTL_CPUINFO" 2>/dev/null | cut -d: -f2 | tr -d ' ')"
_MTL_IS_INTEL=0
[ -r "$_MTL_CPUINFO" ] && [ "$(grep -m1 '^vendor_id' "$_MTL_CPUINFO" 2>/dev/null | cut -d: -f2 | tr -d ' ')" = "GenuineIntel" ] && _MTL_IS_INTEL=1
_MTL_HAS_BATTERY=0
for _MTL_BAT in "$_MTL_POWER_SUPPLY"/*; do
  [ -r "$_MTL_BAT/present" ] && [ "$(cat "$_MTL_BAT/present" 2>/dev/null)" = "1" ] || continue
  [ -r "$_MTL_BAT/type" ] && [ "$(cat "$_MTL_BAT/type" 2>/dev/null)" = "Battery" ] || continue
  [ -r "$_MTL_BAT/scope" ] && [ "$(cat "$_MTL_BAT/scope" 2>/dev/null)" = "Device" ] && continue
  _MTL_HAS_BATTERY=1
  break
done
unset _MTL_BAT
if [ "$_MTL_IS_INTEL" = "1" ] && [ "$_MTL_HAS_BATTERY" = "1" ] && [ "$_MTL_CPU_MODEL" = "170" ]; then
  # The daemon itself, if it is missing (lpmd.sh never ran on this
  # machine: the fork installer does not invoke install/hardware).
  # install + enable only; the restart below starts it.
  if ! pacman -Q intel-lpmd >/dev/null 2>&1; then
    if command -v hexciri-pkg-add >/dev/null 2>&1; then
      hexciri-pkg-add intel-lpmd && info "Installed intel-lpmd (Meteor Lake WLT needs it)" || warn "could not install intel-lpmd, the WLT profile waits until it is installed"
    else
      sudo pacman -S --noconfirm --needed intel-lpmd && info "Installed intel-lpmd (Meteor Lake WLT needs it)" || warn "could not install intel-lpmd, the WLT profile waits until it is installed"
    fi
  fi
  if pacman -Q intel-lpmd >/dev/null 2>&1 && ! systemctl is-enabled --quiet intel_lpmd.service 2>/dev/null; then
    sudo systemctl enable intel_lpmd.service 2>/dev/null && info "Enabled intel_lpmd.service (Meteor Lake WLT)" || warn "could not enable intel_lpmd.service"
  fi
  # Upstream migration's convergence check: drop-in in place, service
  # enabled, ExecStart already points at the config, and either the
  # service is not running (it picks the drop-in up at next start) or
  # the running daemon's cmdline already carries -c <config>.
  _MTL_CONVERGED=0
  if [ -f "$_MTL_DROPIN" ] && systemctl is-enabled --quiet intel_lpmd.service 2>/dev/null &&
    systemctl show -p ExecStart --value intel_lpmd.service 2>/dev/null | grep -qF "$_MTL_CONFIG"; then
    if ! systemctl is-active --quiet intel_lpmd.service; then
      _MTL_CONVERGED=1
    else
      _MTL_PID="$(systemctl show -p MainPID --value intel_lpmd.service 2>/dev/null || true)"
      if [ -n "$_MTL_PID" ] && [ "$_MTL_PID" != "0" ] && [ -r "/proc/$_MTL_PID/cmdline" ] &&
        tr '\0' ' ' <"/proc/$_MTL_PID/cmdline" | grep -qF -- "-c $_MTL_CONFIG"; then
        _MTL_CONVERGED=1
      fi
      unset _MTL_PID
    fi
  fi
  if [ "$_MTL_CONVERGED" = "1" ]; then
    info "Meteor Lake WLT already live (intel_lpmd already runs with $_MTL_CONFIG)"
  elif [ ! -r "$_MTL_CONFIG" ]; then
    warn "intel_lpmd Meteor Lake config $_MTL_CONFIG not readable, WLT profile pending until it lands (next hexciri update)"
  else
    if [ ! -f "$_MTL_DROPIN" ] || ! printf '%s\n' "$_MTL_DROPIN_CONTENT" | cmp -s - "$_MTL_DROPIN"; then
      if sudo install -d -m 0755 "$_MTL_DROPIN_DIR" && printf '%s\n' "$_MTL_DROPIN_CONTENT" | sudo tee "$_MTL_DROPIN" >/dev/null; then
        info "Installed: $_MTL_DROPIN (Meteor Lake WLT drop-in)"
      else
        warn "could not install $_MTL_DROPIN, the WLT profile applies at the next lpmd.sh run"
      fi
    fi
    sudo systemctl daemon-reload 2>/dev/null && info "systemd daemon-reloaded (Meteor Lake WLT drop-in live)" || warn "daemon-reload failed, the WLT drop-in applies at the next boot"
    sudo systemctl try-restart intel_lpmd.service 2>/dev/null && info "Restarted intel_lpmd.service (Meteor Lake WLT now live)" || warn "could not restart intel_lpmd.service, the WLT profile applies at its next start"
  fi
  unset _MTL_CONVERGED
fi
unset _MTL_SYSROOT _MTL_CPUINFO _MTL_POWER_SUPPLY _MTL_CONFIG _MTL_DROPIN_DIR _MTL_DROPIN _MTL_DROPIN_CONTENT _MTL_CPU_MODEL _MTL_IS_INTEL _MTL_HAS_BATTERY
'''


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


try:
    with open(installer) as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in repo, cannot add the Meteor Lake placement block" % installer)

if MARKER in raw:
    print("install.sh Meteor Lake WLT block already present, skipping")
else:
    if raw.count(GUARD) != 1:
        _die('fork-placement-guard fi occurs %d times in install.sh, want exactly 1' % raw.count(GUARD))
    if raw.count(PASSLINE) != 1:
        _die('placement-verified info line occurs %d times in install.sh, want exactly 1 (is patch 79 applied?)' % raw.count(PASSLINE))
    raw = raw.replace(GUARD, NEW_SECTION + '\n' + GUARD, 1)
    if raw.count(MARKER) != 1:
        _die('patched install.sh has the Meteor Lake marker %d times, want exactly 1' % raw.count(MARKER))
    if 'place_staged_system_file "etc/intel_lpmd/hexciri-mtl.xml"' not in raw:
        _die('patched install.sh lacks the hexciri-mtl.xml place call')
    if '10-hexciri-mtl.conf' not in raw:
        _die('patched install.sh lacks the Meteor Lake drop-in')
    _write_atomic(installer, raw)
    print("patched: install.sh Meteor Lake WLT placement + migration block added")

with open(installer) as f:
    raw = f.read()
if raw.count(MARKER) != 1 or raw.count(GUARD) != 1 or raw.count(PASSLINE) != 1:
    _die('install.sh on disk fails validation (marker/guard/pass line counts)')
print("install.sh edit verified (Meteor Lake block present once, guard intact)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. Cross-checks: the two drop-in copies cannot drift ---
bash -n "$INSTALLER" || die "v2/install.sh fails bash -n after the Meteor Lake block edit"
grep -qF 'ExecStart=/usr/bin/intel_lpmd --systemd --dbus-enable -c /etc/intel_lpmd/hexciri-mtl.xml' "$LPmd" || die "staged lpmd.sh lost the Meteor Lake ExecStart line"
grep -qF 'ExecStart=/usr/bin/intel_lpmd --systemd --dbus-enable -c /etc/intel_lpmd/hexciri-mtl.xml' "$INSTALLER" || die "install.sh Meteor Lake block lost the ExecStart line (drift from lpmd.sh)"
grep -qF 'place_staged_system_file "etc/intel_lpmd/hexciri-mtl.xml"' "$INSTALLER" || die "install.sh lacks the hexciri-mtl.xml place call"

printf 'lpmd meteor lake patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 94: intel-lpmd Meteor Lake WLT profile staged + placed (PR #20393; model 170 only, 172 untouched)"
