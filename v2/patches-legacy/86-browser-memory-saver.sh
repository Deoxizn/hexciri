#!/bin/bash
# Hexciri fork patch 86: enable browser Memory Saver policy on <=8 GiB machines
# (upstream PR #20421, dhh).
#
# REVISED 2026-11-28: section 3 now anchors on the placement section's
# final unset LINE by shape, not exact text. The original anchored on
# the exact pre-81 unset line; patch 81 inserts _HWP_CHANGED into
# that line, so the original died with "placement-step unset line
# occurs 0 times" on the first 81-102 update, on every machine.
# Nothing else changed: sections 1-2 and the policy block are
# byte-identical to the original.
#
# What it does, per file (upstream, verbatim except the renames noted below):
#   * default/chromium/policies/hexciri-low-memory.json (new): Chromium
#     managed policy enforcing Memory Saver in Balanced mode
#     (HighEfficiencyModeEnabled + MemorySaverModeSavings 1).
#   * install/helpers/browser-policy.sh: browser_policy_low_memory()
#     (MemTotal <= 9 GiB catches 8 GiB machines while leaving 12 GiB and
#     larger user-controlled; image builds defer to the target's first
#     boot) and a low-memory branch in browser_policy_install_defaults()
#     that installs the policy on low-memory machines and removes it
#     otherwise. Runs wherever install_defaults runs: fresh installs,
#     image first boots (hexciri-provision-owner re-runs
#     browser_policy_setup_dir per managed dir), and theme switches.
#   * v2/install.sh: the upstream migration (migrations/1795788560.sh)
#     ported inline into the patch-79 placement step, so existing
#     installs get the policy on the first update after this patch
#     instead of waiting for a theme switch or reinstall. The fork runs
#     no upstream migrations, so the migration itself is not staged.
#
# Adaptation notes (vs upstream verbatim):
#   * Renames only: omarchy-low-memory.json -> hexciri-low-memory.json,
#     OMARCHY_MEMINFO -> HEXCIRI_MEMINFO, OMARCHY_IMAGE_ROOT ->
#     HEXCIRI_IMAGE_ROOT, /var/lib/omarchy/image/target ->
#     /var/lib/hexciri/image/target, OMARCHY_PATH -> HEXCIRI_PATH.
#     Brave Origin's policy dir IS in BROWSER_POLICY_MANAGED_DIRS
#     (/etc/brave/policies/managed), verified against the live fork, so
#     no dir-list change was needed.
#   * No patch-79 list extension needed: the policy file lives under
#     FORK_OUT/default/chromium/policies/, which the normal placement
#     copy moves to /usr/share/hexciri/default/; patch 79 only places
#     etc/ and system-sleep files. The install.sh block below reads the
#     placed file from $HEXCIRI_PATH, after that copy.
#   * The install.sh block does both directions (install when low
#     memory, remove when not), matching install_defaults, and skips
#     dirs whose hardening checks fail, matching the migration.
#   * No test-file edits: test/shell.d/browser-policy-dir-test.sh is NOT
#     in FORK_OUT (test/ is not an extracted subset), and no existing
#     patch touches tests. The upstream assertions were re-run by hand
#     against the patched files in sim (fake-root harness + fake
#     meminfo); see the README section.
#
# Standalone: bash v2/patches/86-browser-memory-saver.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
# 2026-12-03 installer consolidation: the v2/install.sh edit this patch
# used to make is folded into the committed v2/install.sh. This patch
# now only does its FORK_OUT / other-file work and no longer writes
# install.sh.
#

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "86-browser-memory-saver.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "86-browser-memory-saver.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. New low-memory policy JSON under FORK_OUT/default/chromium/policies/ ---
step "Staging hexciri-low-memory.json browser policy"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 86 low-memory policy staging failed"; }
import json
import sys

fork = sys.argv[1]
target = fork + "/default/chromium/policies/hexciri-low-memory.json"

NEW_FILE = '{\n  "HighEfficiencyModeEnabled": true,\n  "MemorySaverModeSavings": 1\n}\n'


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target) as f:
        existing = f.read()
    if existing == NEW_FILE:
        print("default/chromium/policies/hexciri-low-memory.json already present, skipping")
    else:
        _die("hexciri-low-memory.json already exists with different content, refusing to overwrite")
except FileNotFoundError:
    with open(target, "w") as f:
        f.write(NEW_FILE)
    print("patched: default/chromium/policies/hexciri-low-memory.json staged")

with open(target) as f:
    raw = f.read()
try:
    parsed = json.loads(raw)
except ValueError as e:
    _die("hexciri-low-memory.json is not valid JSON: %s" % e)
if parsed != {"HighEfficiencyModeEnabled": True, "MemorySaverModeSavings": 1}:
    _die("hexciri-low-memory.json content is %r, want HighEfficiencyModeEnabled + MemorySaverModeSavings 1" % parsed)
print("hexciri-low-memory.json verified (valid JSON, Balanced Memory Saver)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. browser-policy.sh: low-memory probe + install_defaults branch ---
step "Adding low-memory probe to browser-policy.sh"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 86 browser-policy.sh edit failed"; }
import sys

fork = sys.argv[1]
helper = fork + "/install/helpers/browser-policy.sh"

# Upstream installs the policy only when MemTotal <= 9 GiB; image builds
# run on the build host, not the target machine, and
# hexciri-provision-owner re-runs browser_policy_setup_dir on the
# target machine's first boot.
LOW_MEMORY_FN = r'''browser_policy_low_memory() {
  local total_kib image_root=""
  # 9 GiB catches 8 GiB machines (MemTotal ~7.3-7.9 GiB) while leaving 12 GiB
  # and larger machines user-controlled.
  local low_memory_kib=9437184

  # Image builds run on the build host, not the target machine; hexciri-provision-owner
  # re-runs browser_policy_setup_dir on the target machine's first boot.
  (( EUID != 0 )) && image_root=${HEXCIRI_IMAGE_ROOT:-}
  [[ ! -e $image_root/var/lib/hexciri/image/target ]] || return 1

  total_kib=$(awk '$1 == "MemTotal:" { print $2; exit }' "${HEXCIRI_MEMINFO:-/proc/meminfo}" 2>/dev/null)
  [[ $total_kib =~ ^[0-9]+$ ]] && (( total_kib > 0 && total_kib <= low_memory_kib ))
}

'''

LINKS_COMMENT = ("# Links reach the browser through hexciri-browser.desktop, so the browser never\n")

DEFAULTS_OLD = ("  if [[ $policy_dir == \"/etc/opt/chrome/policies/managed\" ]]; then\n"
                "    as_root install -m 644 -o root -g root -T \"$HEXCIRI_PATH/default/chromium/policies/chrome-extensions.json\" \"$policy_dir/hexciri-extensions.json\"\n"
                "  fi\n"
                "}\n")
DEFAULTS_NEW = ("  if [[ $policy_dir == \"/etc/opt/chrome/policies/managed\" ]]; then\n"
                "    as_root install -m 644 -o root -g root -T \"$HEXCIRI_PATH/default/chromium/policies/chrome-extensions.json\" \"$policy_dir/hexciri-extensions.json\"\n"
                "  fi\n"
                "\n"
                "  # On <=8 GiB machines, enforce Memory Saver in Balanced mode for Chrome,\n"
                "  # Chromium, and Brave (Edge ignores these keys). Upstream Chromium marks\n"
                "  # HighEfficiencyModeEnabled and MemorySaverModeSavings mandatory-only, so\n"
                "  # policies/recommended/ ignores them; per-site exceptions stay editable.\n"
                "  if browser_policy_low_memory; then\n"
                "    as_root install -m 644 -o root -g root -T \"$HEXCIRI_PATH/default/chromium/policies/hexciri-low-memory.json\" \"$policy_dir/hexciri-low-memory.json\"\n"
                "  else\n"
                "    as_root rm -f \"$policy_dir/hexciri-low-memory.json\"\n"
                "  fi\n"
                "}\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(helper) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: install/helpers/browser-policy.sh not in fork output, browser-policy edit skipped")
    sys.exit(0)

if "browser_policy_low_memory" in raw:
    print("browser-policy.sh low-memory probe already present, skipping")
else:
    if raw.count(LINKS_COMMENT) != 1:
        _die('browser-policy.sh anchor "Links reach the browser" occurs %d times, want exactly 1' % raw.count(LINKS_COMMENT))
    if raw.count(DEFAULTS_OLD) != 1:
        _die('browser-policy.sh install_defaults anchor occurs %d times, want exactly 1' % raw.count(DEFAULTS_OLD))
    if "/etc/brave/policies/managed" not in raw:
        _die('browser-policy.sh has no /etc/brave/policies/managed in BROWSER_POLICY_MANAGED_DIRS, Brave Origin would miss the policy')
    raw = raw.replace(LINKS_COMMENT, LOW_MEMORY_FN + LINKS_COMMENT, 1)
    raw = raw.replace(DEFAULTS_OLD, DEFAULTS_NEW, 1)
    with open(helper, "w") as f:
        f.write(raw)
    print("patched: browser-policy.sh low-memory probe + install branch added")

with open(helper) as f:
    raw = f.read()
for needle in ("browser_policy_low_memory() {",
               "local low_memory_kib=9437184",
               "${HEXCIRI_MEMINFO:-/proc/meminfo}",
               "${HEXCIRI_IMAGE_ROOT:-}",
               "/var/lib/hexciri/image/target",
               "$policy_dir/hexciri-low-memory.json"):
    if raw.count(needle) < 1:
        _die('patched browser-policy.sh lacks %r' % needle)
if "OMARCHY_MEMINFO" in raw or "OMARCHY_IMAGE_ROOT" in raw or "/var/lib/omarchy/image/target" in raw:
    _die('patched browser-policy.sh still carries an OMARCHY_* name in the low-memory hunk')
print("browser-policy.sh edit verified (probe + install/remove branch, Brave dir present)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. The edited shell files must still parse ---
bash -n "$FORK_OUT/install/helpers/browser-policy.sh" || die "browser-policy.sh fails bash -n after the low-memory edit"

printf 'browser memory saver patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 86: browser Memory Saver policy on <=8 GiB machines (PR #20421)"
