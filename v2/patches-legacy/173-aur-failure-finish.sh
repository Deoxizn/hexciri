#!/usr/bin/env bash
# Hexciri fork patch 173: finish the update when an AUR package fails
# to update (upstream #18279, commit 8f3b589).
#
# What upstream does:
# - omarchy-update: a failed AUR update no longer aborts the update.
#   It sets aur_updated=0 and continues, so boot verification and the
#   reboot prompt still happen. A yellow warning names the retry
#   command (`omarchy update aur pkgs`) after the mise failure warning.
# - cli.json gains update.aurFailed: "Some AUR packages could not be
#   updated. Review the errors above and run %1 to retry."
# - docs/update-process.md updated (no fork target: the fork's FORK_OUT
#   has no docs/ dir, so that hunk is skipped).
# - Test files skipped (no test/ dir in FORK_OUT).
#
# Fork adaptations:
# - Renamed omarchy -> hexciri (i18n keys, retry command
#   'hexciri update aur pkgs').
# - The AUR anchor is the post-167/168 state: patch 167 added the
#   restart-browser call after the AUR line and patch 168 added
#   `|| true` to it, so this patch anchors on the AUR comment + line
#   only, which both left untouched. It must run after 167 in MANIFEST
#   order (167's anchor included the AUR line in its context).
#
# Standalone: bash v2/patches/173-aur-failure-finish.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "173-aur-failure-finish.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "173-aur-failure-finish.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. FORK_OUT edits ---
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 173 FORK_OUT edit failed"; }
import json, sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-update",
     "  # AUR packages build against the upgraded system, so they go after it, and\n"
     "  # share the update's one authorization like every step before them.\n"
     "  hexciri-update-aur-pkgs\n",
     "  # AUR packages build against the upgraded system, so they go after it, and\n"
     "  # share the update's one authorization like every step before them. One\n"
     "  # broken AUR package must not skip boot verification or the reboot prompt.\n"
     "  aur_updated=1\n"
     "  hexciri-update-aur-pkgs || aur_updated=0\n",
     "update: AUR failure does not abort the update"),
    ("bin/hexciri-update",
     '  if (( mise_updated == 0 )); then\n'
     '    echo -e "\\e[33m\\n$(hexciri-i18n update.miseFailed "\'hexciri update mise\'")\\e[0m" >&2\n'
     '  fi\n',
     '  if (( mise_updated == 0 )); then\n'
     '    echo -e "\\e[33m\\n$(hexciri-i18n update.miseFailed "\'hexciri update mise\'")\\e[0m" >&2\n'
     '  fi\n'
     '\n'
     '  if (( aur_updated == 0 )); then\n'
     '    echo -e "\\e[33m\\n$(hexciri-i18n update.aurFailed "\'hexciri update aur pkgs\'")\\e[0m" >&2\n'
     '  fi\n',
     "update: AUR failure warning with retry command"),
    ("default/i18n/en/cli.json",
     '  "update.miseFailed": "Some mise tools could not be updated. Review the errors above and run %1 to retry.",\n',
     '  "update.miseFailed": "Some mise tools could not be updated. Review the errors above and run %1 to retry.",\n'
     '  "update.aurFailed": "Some AUR packages could not be updated. Review the errors above and run %1 to retry.",\n',
     "cli.json: update.aurFailed string"),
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

# cli.json must still parse.
try:
    json.loads(open(root + "/default/i18n/en/cli.json").read())
except Exception as e:
    print("ERROR: cli.json does not parse after the AUR edit: %s" % e, file=sys.stderr)
    sys.exit(1)

for label in changed:
    print("patched: %s" % label)
print("AUR failure finish edits: %d applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
bash -n "$FORK_OUT/bin/hexciri-update" || die "bash -n failed on hexciri-update"
grep -q 'aur_updated=1' "$FORK_OUT/bin/hexciri-update" || die "update lost the aur_updated flag"
grep -q 'hexciri-update-aur-pkgs || aur_updated=0' "$FORK_OUT/bin/hexciri-update" || die "update lost the AUR failure tolerance"
grep -q 'update.aurFailed' "$FORK_OUT/bin/hexciri-update" || die "update lost the AUR failure warning"
grep -q "'hexciri update aur pkgs'" "$FORK_OUT/bin/hexciri-update" || die "update lost the AUR retry command"
grep -q 'update.aurFailed' "$FORK_OUT/default/i18n/en/cli.json" || die "cli.json lost update.aurFailed"
grep -q 'hexciri-restart-browser --quiet || true' "$FORK_OUT/bin/hexciri-update" || die "update lost the patch 168 restart-browser call"
printf 'AUR failure finish patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 173: finish the update when an AUR package fails to update (upstream #18279; aur_updated flag, retry warning)"
