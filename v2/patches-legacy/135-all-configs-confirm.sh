#!/usr/bin/env bash
# Hexciri fork patch 135: confirm guard before resetting all configs.
#
# The gap (patch 52's open follow-up, 2026-11-27): the "All configs"
# row (Setup > Config > Factory Reset > All configs) runs
# hexciri-reinstall-configs directly in a floating terminal, and that
# command has no internal confirmation prompt. It replays /etc/skel
# over $HOME, overwriting every user config change (.bashrc,
# .config/**, and more), so a stray pick silently destroys a user's
# customisations. The menu has no gum-confirm convention on rows, so
# the guard belongs in the command itself, where it protects every
# invocation (menu row and `hexciri reinstall-configs` alike).
#
# The fix, in two files:
# 1. bin/hexciri-reinstall-configs: after the root check, before the
#    reset, ask with gum confirm ("Reset ALL Hexciri configs to
#    shipped defaults? Your config changes will be overwritten.").
#    A "no" (or a missing gum, which fails the confirm) exits 0
#    without touching anything. Skipped when
#    HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1 is set.
# 2. bin/hexciri-reinstall: it already gum-confirms before calling
#    reinstall-configs ("Are you sure you want to reinstall and lose
#    config changes?"), so it sets
#    HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1 for that call and does not
#    double-prompt. The outer confirm still protects the reinstall
#    flow.
#
# Standalone: bash v2/patches/135-all-configs-confirm.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A missing file or anchor dies loudly, so a real
#   upstream drift fails loud instead of shipping unpatched.
#
# Sim: parked-items-work/sim-135.py replays this patch onto a mock
# FORK_OUT carrying the live renamed scripts (pinned upstream
# 94a8c3c, renamed) and checks: bash -n clean, idempotent second
# run, the confirm present in reinstall-configs and the env var set
# in reinstall, and the behavior: confirm-yes proceeds to reset,
# confirm-no exits 0 without resetting, the env var skips the
# confirm, and reinstall confirms once then resets without a second
# prompt.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "135-all-configs-confirm.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "135-all-configs-confirm.sh: $1" >&2; exit 1; }
CHANGED=0

# --- bin/hexciri-reinstall-configs: gum confirm before the reset ---
# --- bin/hexciri-reinstall: skip it (already confirmed above) ---
step "Adding the All-configs confirm guard (patch 135)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 135 confirm-guard edit failed"; }
import sys

root = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


# 1. reinstall-configs: confirm after the root check, before the reset.
rel1 = "bin/hexciri-reinstall-configs"
try:
    with open(root + "/" + rel1, encoding="utf-8") as f:
        s1 = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot add the confirm guard" % rel1)

MARKER1 = "# Patch 135: confirm before resetting all configs"
if MARKER1 in s1:
    print("reinstall-configs confirm guard: already present, skipping")
else:
    OLD1 = '''echo "Resetting Hexciri user configs to shipped defaults..."'''
    NEW1 = '''# Patch 135: confirm before resetting all configs. This command
# replays /etc/skel over $HOME, overwriting every user config change.
# The "All configs" menu row runs it directly with no prompt, so
# confirm here. A "no" (or a missing gum, which fails the confirm)
# exits 0 without touching anything. Skipped when
# HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1, which hexciri-reinstall sets
# because it already confirmed above.
if [ -z "${HEXCIRI_REINSTALL_CONFIGS_CONFIRMED:-}" ]; then
  if ! gum confirm "Reset ALL Hexciri configs to shipped defaults? Your config changes will be overwritten."; then
    exit 0
  fi
fi

echo "Resetting Hexciri user configs to shipped defaults..."'''
    if s1.count(OLD1) != 1:
        _die("anchor not found exactly once in %s (count %d): Resetting echo" % (rel1, s1.count(OLD1)))
    s1 = s1.replace(OLD1, NEW1, 1)
    with open(root + "/" + rel1, "w", encoding="utf-8") as f:
        f.write(s1)
    print("patched: reinstall-configs confirms before resetting all configs")

# 2. reinstall: set the skip var (it already confirmed above).
rel2 = "bin/hexciri-reinstall"
try:
    with open(root + "/" + rel2, encoding="utf-8") as f:
        s2 = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot set the confirm skip" % rel2)

MARKER2 = "HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1 hexciri-reinstall-configs"
if MARKER2 in s2:
    print("reinstall confirm skip: already present, skipping")
else:
    OLD2 = "  hexciri-reinstall-configs\n"
    NEW2 = "  HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1 hexciri-reinstall-configs\n"
    if s2.count(OLD2) != 1:
        _die("anchor not found exactly once in %s (count %d): reinstall-configs call" % (rel2, s2.count(OLD2)))
    s2 = s2.replace(OLD2, NEW2, 1)
    with open(root + "/" + rel2, "w", encoding="utf-8") as f:
        f.write(s2)
    print("patched: reinstall skips the inner confirm (already confirmed above)")
PY
cat "$_PY_OUT" >>"$_patch_log"
CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
rm -f "$_PY_OUT"

# --- Validation ---
bash -n "$FORK_OUT/bin/hexciri-reinstall-configs" || die "bash -n failed on patched hexciri-reinstall-configs"
bash -n "$FORK_OUT/bin/hexciri-reinstall" || die "bash -n failed on patched hexciri-reinstall"
grep -Fq '# Patch 135: confirm before resetting all configs' "$FORK_OUT/bin/hexciri-reinstall-configs" || die "reinstall-configs lost the patch 135 marker"
grep -Fq 'gum confirm "Reset ALL Hexciri configs to shipped defaults? Your config changes will be overwritten."' "$FORK_OUT/bin/hexciri-reinstall-configs" || die "reinstall-configs lost the confirm prompt"
grep -Fq 'HEXCIRI_REINSTALL_CONFIGS_CONFIRMED=1 hexciri-reinstall-configs' "$FORK_OUT/bin/hexciri-reinstall" || die "reinstall lost the confirm skip"
grep -Fq 'gum confirm "Are you sure you want to reinstall and lose config changes?"' "$FORK_OUT/bin/hexciri-reinstall" || die "reinstall lost its own confirm"

printf 'all-configs-confirm patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 135: All-configs now confirms before resetting (reinstall keeps its single confirm)"
