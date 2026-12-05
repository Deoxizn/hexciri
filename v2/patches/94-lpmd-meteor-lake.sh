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
# 2026-12-05: patch 130 folded in (patch 130 deleted). Section 3 below
# is 130's install-time lpmd.sh invocation, verbatim: it inserts its
# block into install.sh immediately before this patch's placement step
# (anchored on the step line), so on fresh installs the daemon is
# installed before 94 configures its drop-in. Section 0's early exit
# now also requires the 130 block present, so a tree that somehow has
# the drop-in + xml + 94 block but never ran 130 still gets the invoke.
#
# Syntax check note: the staged xml is validated by python
# xml.etree (well-formed + the model-170 States block); the staged
# lpmd.sh and the edited install.sh get bash -n.
# 2026-12-03 installer consolidation: the v2/install.sh placement block
# this patch used to add is folded into the committed v2/install.sh.
# This patch now only stages the lpmd.sh edit + the XML; its section-4
# cross-checks still verify the folded block is present in install.sh.
#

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
_INSTALL130_DONE=0
[ -f "$INSTALLER_DIR/install.sh" ] && grep -qF '# Patch 130: run lpmd.sh at install time (fresh-install gap)' "$INSTALLER_DIR/install.sh" 2>/dev/null && _INSTALL130_DONE=1
if [ "$_LPMD_DONE" = "1" ] && [ "$_XML_DONE" = "1" ] && [ "$_INSTALL_DONE" = "1" ] && [ "$_INSTALL130_DONE" = "1" ]; then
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

# --- 3. install.sh: run lpmd.sh at install time (folded from patch 130) ---
# 130's block, verbatim: invoke the staged lpmd.sh from install.sh's
# placement step, right before the Meteor Lake block below, so the
# daemon is installed before 94 configures its drop-in. Skips when
# the marker is already present (second invocation of one update).
# --- install.sh: run lpmd.sh at install time (patch 130) ---
step "Adding the lpmd.sh install-time invocation to install.sh (patch 130)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 130 install.sh edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]
rel = "install.sh"
path = os.path.join(install_dir, rel)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in installer dir, cannot add the lpmd.sh invocation" % rel)

MARKER = "# Patch 130: run lpmd.sh at install time (fresh-install gap)"
if MARKER in s:
    print("install.sh lpmd.sh invocation: already present, skipping")
    sys.exit(0)

STEP = r'''# Patch 130: run lpmd.sh at install time (fresh-install gap).
# install/hardware/intel/lpmd.sh is never run by the fork installer on
# fresh installs (copy_subsets never copies install/hardware, and
# bin/omarchy-apply-hardware is not in is_allowed_bin), so the
# intel-lpmd daemon only arrives on the first hexciri update. Patch 90
# stages lpmd.sh into FORK_OUT/install/hardware/ and placement copies
# it to $HEXCIRI_PATH/install/hardware/, but nothing invokes it. Run it
# here, in the placement step, right before patch 94's Meteor Lake
# block (so the daemon is installed before 94 configures its drop-in).
# The placement step runs on fresh installs and on every update,
# including --re-apply. lpmd.sh gates itself on Intel + battery + a
# supported CPU model and installs + enables the daemon; on any other
# machine it exits 0. A failure only warns, it never aborts the
# install or update.
step "Running intel-lpmd setup (patch 130, lpmd.sh)"
if [ -x "$HEXCIRI_PATH/install/hardware/intel/lpmd.sh" ]; then
  if bash "$HEXCIRI_PATH/install/hardware/intel/lpmd.sh"; then
    info "intel-lpmd setup ran (lpmd.sh; installs + enables the daemon on supported Intel laptops)"
  else
    warn "lpmd.sh failed, intel-lpmd may not be installed (run by hand: bash /usr/share/hexciri/install/hardware/intel/lpmd.sh)"
  fi
else
  warn "lpmd.sh not found at $HEXCIRI_PATH/install/hardware/intel/lpmd.sh (patch 90 stages it; intel-lpmd setup skipped)"
fi

'''

anchor = 'step "Placing intel-lpmd Meteor Lake config (patch 94)"\n'
if s.count(anchor) != 1:
    _die("anchor not found exactly once in %s (count %d): patch 94 Meteor Lake step" % (rel, s.count(anchor)))
s = s.replace(anchor, STEP + anchor, 1)

# Atomic write: temp file in the same directory + rename, mode preserved.
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.130.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, stat.S_IMODE(os.stat(path).st_mode))
    os.replace(tmp, path)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
print("patched: lpmd.sh invocation inserted")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched install.sh must still parse, step intact ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 130 edit"
grep -Fq '# Patch 130: run lpmd.sh at install time (fresh-install gap)' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 130 marker"
[ "$(grep -Fc '# Patch 130: run lpmd.sh at install time (fresh-install gap)' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh patch 130 marker occurs more than once"
grep -Fq 'bash "$HEXCIRI_PATH/install/hardware/intel/lpmd.sh"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 130 lpmd.sh invocation"
grep -Fq 'step "Placing intel-lpmd Meteor Lake config (patch 94)"' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 94 step"

printf 'lpmd-fresh-install patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 130: lpmd.sh now runs at install time (fresh installs get intel-lpmd)"

# --- 4. Cross-checks: the two drop-in copies cannot drift ---
bash -n "$INSTALLER" || die "v2/install.sh fails bash -n after the Meteor Lake block edit"
grep -qF 'ExecStart=/usr/bin/intel_lpmd --systemd --dbus-enable -c /etc/intel_lpmd/hexciri-mtl.xml' "$LPmd" || die "staged lpmd.sh lost the Meteor Lake ExecStart line"
grep -qF 'ExecStart=/usr/bin/intel_lpmd --systemd --dbus-enable -c /etc/intel_lpmd/hexciri-mtl.xml' "$INSTALLER" || die "install.sh Meteor Lake block lost the ExecStart line (drift from lpmd.sh)"
grep -qF 'place_staged_system_file "etc/intel_lpmd/hexciri-mtl.xml"' "$INSTALLER" || die "install.sh lacks the hexciri-mtl.xml place call"

printf 'lpmd meteor lake patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 94: intel-lpmd Meteor Lake WLT profile staged + placed (PR #20393; model 170 only, 172 untouched) + lpmd.sh runs at install time (patch 130 folded in)"
