#!/usr/bin/env bash
# Hexciri fork patch 158: show passwordless sudo indicator only while
# active (upstream #20941, 1b05ef5, partial).
#
# What upstream does: passwordless login and sudo indicators show only while
# active (revealWhenInactive: false, no inactive text/tooltip, inactive click
# does nothing) and their bar.* i18n keys go.
#
# Fork evaluation:
# - PORTED in part: the BarIndicator.qml comment (a passwordless security
#   override joins remote sessions as show-only-while-active), the
#   PasswordlessSudo.qml hunks (sudo exists in the fork), and removal of
#   only the bar.passwordlessSudo i18n key.
# - SKIPPED: the PasswordlessLogin.qml hunks and the bar.passwordlessLogin
#   key. The fork has no PasswordlessLogin.qml and no bar.passwordlessLogin
#   key: the foundation commit 105d18d53 (#20406, "Add Passwordless Login to
#   Setup > Security") was never ported, so there is no
#   hexciri-setup-security-passwordless-login bin and no login indicator to
#   change. The whole of 37eb0a3 (#20448) is skipped for the same reason:
#   its lid-close/sleep-lock hunks would call a bin that does not exist.
#   Tests are skipped (no test/ dir in FORK_OUT).
#
# Standalone: bash v2/patches/158-passwordless-indicators.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "158-passwordless-indicators.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "158-passwordless-indicators.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %%s\n' "$rel" >>"$_patch_log"
}
# Replace a whole file from stdin; idempotent via content compare (a missing
# file is created). Used only where upstream rewrote the file end to end.
replace_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ] && cmp -s "$tmp" "$dest"; then
    printf '%%s: already present, skipping\n' "$rel" >>"$_patch_log"
    rm -f "$tmp"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: replaced %%s\n' "$rel" >>"$_patch_log"
}

step "Porting upstream edits (passwordless-indicators)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 158 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/Ui/BarIndicator.qml',
     '  // An indicator with nothing to turn on, such as a remote session, shows only\n  // while it is active, never among the inactive ones a hover reveals.', "  // An indicator that shouldn't be turned on from the bar, such as a remote\n  // session or a passwordless security override, shows only while it is active,\n  // never among the inactive ones a hover reveals.",
     'BarIndicator: passwordless overrides show only while active'),
    ('shell/plugins/bar/indicators/PasswordlessSudo.qml',
     '  activeText: "\U000f07f5"\n  inactiveText: "\U000f07f5"\n', '  activeText: "\U000f07f5"\n',
     'PasswordlessSudo: drop inactive text'),
    ('shell/plugins/bar/indicators/PasswordlessSudo.qml',
     '  inactiveTooltipText: I18n.t("bar.passwordlessSudo")\n', '',
     'PasswordlessSudo: drop inactive tooltip'),
    ('shell/plugins/bar/indicators/PasswordlessSudo.qml',
     '  useActiveColor: true\n  activeColor: Commons.Color.urgent\n', '  useActiveColor: true\n  activeColor: Commons.Color.urgent\n  revealWhenInactive: false\n',
     'PasswordlessSudo: revealWhenInactive false'),
    ('shell/plugins/bar/indicators/PasswordlessSudo.qml',
     '  onPressed: function() {\n    if (!root.bar || disableProc.running) return\n    if (root.granted) disableProc.running = true\n    else root.bar.run("hexciri-launch-floating-terminal-with-presentation hexciri-sudo-passwordless")\n  }', '  onPressed: function() {\n    if (!root.bar || disableProc.running || !root.granted) return\n    disableProc.running = true\n  }',
     'PasswordlessSudo: inactive click does nothing'),
    ('default/i18n/en/shell.json',
     '  "bar.passwordlessSudo": "Passwordless Sudo",\n', '',
     'i18n: drop bar.passwordlessSudo key'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 158: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q 'revealWhenInactive: false' "$FORK_OUT/shell/plugins/bar/indicators/PasswordlessSudo.qml" || die "PasswordlessSudo lost revealWhenInactive"
if grep -q 'bar.passwordlessSudo"' "$FORK_OUT/default/i18n/en/shell.json"; then
  die "shell.json still has bar.passwordlessSudo"
fi
if grep -q 'inactiveText' "$FORK_OUT/shell/plugins/bar/indicators/PasswordlessSudo.qml"; then
  die "PasswordlessSudo still has inactive text"
fi
printf 'passwordless indicators patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 158: passwordless sudo indicator active-only (login half skipped, no fork target; #20448 skipped)"
