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

# --- 3. Port the upstream migration into the patch-79 placement step ---
# Existing installs never re-run browser_policy_setup_dir on update (only
# fresh installs, image first boots, and theme switches do), so without
# this block the policy would only land for them at the next theme
# switch. Patch 80's pattern: python edit of v2/install.sh, inserted
# before the placement section's final unset, so it runs in full mode
# AND in --re-apply (patch-only hexciri update) mode.
# Anchor: that final unset LINE by shape (starts with "unset _SYSROOT",
# contains _OOMD_RESTART), not by exact text. Patch 81 inserts
# _HWP_CHANGED into the line and later patches append more flags the
# same way, so an exact-text anchor breaks as soon as any of them runs.
# If the section is genuinely absent this still dies naming patch 79:
# in a normal apply.sh run 79 always precedes 86, so an absent section
# means something is wrong upstream of this patch, and embedding a
# copy of 79's whole section here would only mask it.
step "Adding low-memory policy application to the placement step"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 86 install.sh edit failed"; }
import sys

repo = sys.argv[1]
installer = repo + "/v2/install.sh"

MARKER = "# Patch 86: browser Memory Saver on <=8 GiB machines (upstream PR #20421"
PLACEMENT_MARKER = "# --- Place staged system configs (patches 38, 39, 48, 55, 62, 63, 64, 65) ---"


def _unset_lines(text):
    # The placement section's final unset line, by shape: the one line
    # starting with "unset _SYSROOT" whose flag list ends with
    # _OOMD_RESTART. Its exact text changes as patches extend the
    # placement step (81 inserts _HWP_CHANGED, 91 appends _LOWMEM_*
    # flags), so only the shape is stable.
    return [ln for ln in text.splitlines()
            if ln.startswith("unset _SYSROOT") and "_OOMD_RESTART" in ln]

NEW_BLOCK = r'''# Patch 86: browser Memory Saver on <=8 GiB machines (upstream PR #20421
# migration, ported inline: the fork runs no upstream migrations, so the
# migration file itself is not staged). Fresh installs and image first
# boots get the policy from browser_policy_install_defaults; existing
# installs get it here, on the first update after this patch. Runs on
# every update, both directions, cmp-guarded so a second run changes
# nothing: install when low memory, remove when not. Dirs whose
# hardening checks fail are skipped, as in the migration. The policy
# file comes from the placement copy above
# ($HEXCIRI_PATH/default/chromium/policies/hexciri-low-memory.json); if
# it is missing the block warns and moves on, it never dies the update.
if [ -f "$HEXCIRI_PATH/install/helpers/browser-policy.sh" ] && [ -f "$HEXCIRI_PATH/default/chromium/policies/hexciri-low-memory.json" ]; then
  # shellcheck disable=SC1091
  source "$HEXCIRI_PATH/install/helpers/browser-policy.sh"
  _LOW_MEM_POLICY="$HEXCIRI_PATH/default/chromium/policies/hexciri-low-memory.json"
  if browser_policy_low_memory; then
    for _dir in "${BROWSER_POLICY_MANAGED_DIRS[@]}"; do
      browser_policy_dir_hardened "$_dir" && browser_policy_parents_hardened "$_dir" || continue
      cmp -s "$_LOW_MEM_POLICY" "$_dir/hexciri-low-memory.json" 2>/dev/null && continue
      if as_root install -m 644 -o root -g root -T "$_LOW_MEM_POLICY" "$_dir/hexciri-low-memory.json"; then
        info "Installed browser Memory Saver policy: $_dir/hexciri-low-memory.json (<=8 GiB machine)"
      else
        warn "could not install browser Memory Saver policy in $_dir"
      fi
    done
  else
    for _dir in "${BROWSER_POLICY_MANAGED_DIRS[@]}"; do
      [ -e "$_dir/hexciri-low-memory.json" ] || continue
      if as_root rm -f "$_dir/hexciri-low-memory.json"; then
        info "Removed browser Memory Saver policy: $_dir/hexciri-low-memory.json (>8 GiB machine)"
      else
        warn "could not remove browser Memory Saver policy in $_dir"
      fi
    done
  fi
  unset _LOW_MEM_POLICY _dir
else
  warn "browser Memory Saver policy source missing, skipping low-memory policy application"
fi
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


def _validate(text, where):
    if text.count(MARKER) != 1:
        _die('patch 86 marker occurs %d times in %s, want exactly 1' % (text.count(MARKER), where))
    if len(_unset_lines(text)) != 1:
        _die('placement-step unset line occurs %d times in %s, want exactly 1' % (len(_unset_lines(text)), where))
    if text.count(PLACEMENT_MARKER) != 1:
        _die('placement-step marker occurs %d times in %s, want exactly 1' % (text.count(PLACEMENT_MARKER), where))
    if "browser_policy_low_memory" not in text:
        _die('patched install.sh lacks browser_policy_low_memory (%s)' % where)


try:
    with open(installer) as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in repo, cannot add the low-memory policy block" % installer)

if MARKER in raw:
    print("install.sh low-memory policy block already present, skipping")
else:
    _unset = _unset_lines(raw)
    if len(_unset) != 1:
        _die('placement-step unset line occurs %d times, want exactly 1 (patch 79 placement step not applied?)' % len(_unset))
    raw = raw.replace(_unset[0] + "\n", NEW_BLOCK + _unset[0] + "\n", 1)
    # Validate the edited text BEFORE writing anything, so a failed
    # check can never leave a half-edited install.sh on disk.
    _validate(raw, "edited text (not yet written)")
    _write_atomic(installer, raw)
    print("patched: install.sh placement step now applies the low-memory browser policy (patch 86)")

# --- final on-disk validation: the block must be present exactly once, the guard intact ---
with open(installer) as f:
    raw = f.read()
_validate(raw, "v2/install.sh on disk")
print("install.sh edit verified (low-memory policy block present once, placement step intact)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. The edited shell files must still parse ---
bash -n "$FORK_OUT/install/helpers/browser-policy.sh" || die "browser-policy.sh fails bash -n after the low-memory edit"
bash -n "$HEXCIRI_REPO_ROOT/v2/install.sh" || die "v2/install.sh fails bash -n after the low-memory policy edit"

printf 'browser memory saver patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 86: browser Memory Saver policy on <=8 GiB machines (PR #20421)"
