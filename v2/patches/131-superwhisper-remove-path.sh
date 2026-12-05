#!/usr/bin/env bash
# Hexciri fork patch 131: superwhisper remove leaves a stale panel symlink.
#
# The bug (2026-11-28, patch 102 README): the fork's
# hexciri-remove-dictation-superwhisper unlinks
# /opt/superwhisper/assets/hexciri-plugin/superwhisper-panel, but the
# installed payload's real path is
# /opt/superwhisper/assets/omarchy-plugin/superwhisper-panel. The fork
# rename rewrote the bundle path; the remove script's unlink check
# never matches, so removing Superwhisper leaves a stale
# ~/.config/hexciri/plugins/superwhisper-panel symlink behind.
#
# Why the payload path stays omarchy-plugin: it is the vendor
# release's own bundle name, not a Hexciri path. The vendored
# repack's setup-user (v2/repacks/superwhisper-bin/setup-user, line
# 79) creates the symlink pointing at
# /opt/superwhisper/assets/omarchy-plugin/superwhisper-panel and says
# so in its header comment ("the /opt/superwhisper/assets/
# omarchy-plugin/ bundle path stays: it is the vendor release's own
# name"). Only the config path is renamed (config_home/omarchy/plugins
# -> config_home/hexciri/plugins). The remove script must expect the
# same target setup-user creates, or its unlink_package_link guard
# (rm only when readlink matches the expected target) never fires.
#
# The fix: in FORK_OUT/bin/hexciri-remove-dictation-superwhisper,
# restore the vendor bundle path in the unlink target, keeping the
# renamed config path (hexciri/plugins). This patch runs in the patch
# phase, after the fork rename, so the rename cannot rewrite it back
# in the same run; on the next update the rename reverts it and this
# patch re-applies, like any other fork patch.
#
# Standalone: bash v2/patches/131-superwhisper-remove-path.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A missing file or anchor dies loudly, so a real
#   upstream drift fails loud instead of shipping unpatched.
#
# Sim: parked-items-work/sim-131.py replays this patch onto a mock
# FORK_OUT carrying the live renamed remove script and checks:
# bash -n clean, idempotent second run, the unlink target is the
# vendor omarchy-plugin path (config path stays hexciri/plugins),
# and the fixed script actually unlinks a symlink pointing at the
# vendor path while leaving a symlink pointing elsewhere alone.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "131-superwhisper-remove-path.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "131-superwhisper-remove-path.sh: $1" >&2; exit 1; }
CHANGED=0

# --- bin/hexciri-remove-dictation-superwhisper: restore vendor bundle path ---
step "Fixing the superwhisper remove unlink target (patch 131)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 131 remove-script edit failed"; }
import sys

root = sys.argv[1]
rel = "bin/hexciri-remove-dictation-superwhisper"
fp = root + "/" + rel


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot fix the superwhisper remove unlink target" % rel)

MARKER = "# Patch 131: the /opt payload path is the vendor release's own bundle"
if MARKER in s:
    print("superwhisper remove unlink target: already present, skipping")
    sys.exit(0)

OLD = 'unlink_package_link "$config_home/hexciri/plugins/superwhisper-panel" /opt/superwhisper/assets/hexciri-plugin/superwhisper-panel'
NEW = '''# Patch 131: the /opt payload path is the vendor release's own bundle
# name (omarchy-plugin), NOT the renamed hexciri-plugin. The fork
# rename rewrote this target, so the unlink check never matched the
# symlink setup-user creates (which points at omarchy-plugin), and
# removing Superwhisper left a stale
# ~/.config/hexciri/plugins/superwhisper-panel symlink behind. Keep
# the config path renamed (hexciri/plugins); restore the vendor
# bundle path here so the unlink matches what setup-user installed.
unlink_package_link "$config_home/hexciri/plugins/superwhisper-panel" /opt/superwhisper/assets/omarchy-plugin/superwhisper-panel'''
if s.count(OLD) != 1:
    _die("anchor not found exactly once in %s (count %d): superwhisper-panel unlink" % (rel, s.count(OLD)))
s = s.replace(OLD, NEW, 1)
with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: superwhisper remove unlink target restored to the vendor omarchy-plugin path")
PY
cat "$_PY_OUT" >>"$_patch_log"
CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
rm -f "$_PY_OUT"

# --- Validation: patched remove script must still parse ---
bash -n "$FORK_OUT/bin/hexciri-remove-dictation-superwhisper" || die "bash -n failed on patched hexciri-remove-dictation-superwhisper"
grep -Fq '/opt/superwhisper/assets/omarchy-plugin/superwhisper-panel' "$FORK_OUT/bin/hexciri-remove-dictation-superwhisper" || die "remove script lost the vendor omarchy-plugin unlink target"
grep -Fq '"$config_home/hexciri/plugins/superwhisper-panel"' "$FORK_OUT/bin/hexciri-remove-dictation-superwhisper" || die "remove script lost the renamed hexciri/plugins config path"
[ "$(grep -Fc '/opt/superwhisper/assets/hexciri-plugin/superwhisper-panel' "$FORK_OUT/bin/hexciri-remove-dictation-superwhisper")" = "0" ] || die "remove script still carries the renamed hexciri-plugin unlink target"

printf 'superwhisper-remove-path patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 131: superwhisper remove now unlinks the real panel symlink (vendor omarchy-plugin path)"
