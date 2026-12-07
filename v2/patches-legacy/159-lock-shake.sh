#!/usr/bin/env bash
# Hexciri fork patch 159: shake the lock screen field on a wrong
# password (upstream #20682, 98ae695).
#
# What upstream does: a failed unlock only swapped the field's text for the
# failure message. The field now shakes like a head saying no: four swings
# that die down over 250ms, via a Translate transform on the input field,
# running when failedAttempts goes up (a new lock resets the count to 0, so
# it does not shake; guarded against initial construction and reduced
# motion). Durations go through Style.duration(), so turning animations off
# turns it off too.
#
# Fork evaluation:
# - PORTED whole: LockView.qml only. All anchors verified against the
#   post-replay fork (onPasswordTextChanged, Component.onCompleted, the
#   radius/clip field block). Prior patch 85 touches LockView.qml but not
#   this region.
#
# Standalone: bash v2/patches/159-lock-shake.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "159-lock-shake.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "159-lock-shake.sh: $1" >&2; exit 1; }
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

step "Porting upstream edits (lock-shake)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 159 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/plugins/lock/LockView.qml',
     '  property string passwordText: ""\n  property bool syncingPasswordText: false\n', '  property string passwordText: ""\n  property bool syncingPasswordText: false\n  property bool viewReady: false\n',
     'LockView: viewReady flag'),
    ('shell/plugins/lock/LockView.qml',
     '  onPasswordTextChanged: syncPasswordText()\n', '  onPasswordTextChanged: syncPasswordText()\n  // Shake on a wrong password, not on initial construction or reset to 0.\n  onFailedAttemptsChanged: {\n    if (!viewReady) return\n    if (failedAttempts > 0 && !Style.reduceMotion) {\n      shakeAnimation.restart()\n    } else {\n      shakeAnimation.stop()\n      shakeTransform.x = 0\n    }\n  }\n',
     'LockView: shake on failed-attempts change'),
    ('shell/plugins/lock/LockView.qml',
     '  Component.onCompleted: {\n    syncPasswordText()', '  Component.onCompleted: {\n    viewReady = true\n    syncPasswordText()',
     'LockView: mark view ready on completion'),
    ('shell/plugins/lock/LockView.qml',
     '      radius: Style.cornerRadius\n      clip: true\n', '      radius: Style.cornerRadius\n      clip: true\n\n      transform: Translate {\n        id: shakeTransform\n\n        // A head shaking no: four swings that die down, 250ms in all.\n        SequentialAnimation on x {\n          id: shakeAnimation\n          running: false\n          NumberAnimation { to: -14; duration: Style.duration(45); easing.type: Easing.OutQuad }\n          NumberAnimation { to: 12; duration: Style.duration(65); easing.type: Easing.InOutSine }\n          NumberAnimation { to: -8; duration: Style.duration(55); easing.type: Easing.InOutSine }\n          NumberAnimation { to: 4; duration: Style.duration(45); easing.type: Easing.InOutSine }\n          NumberAnimation { to: 0; duration: Style.duration(40); easing.type: Easing.OutQuad }\n        }\n      }\n',
     'LockView: shake transform on the password field'),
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
print("patch 159: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q 'shakeAnimation' "$FORK_OUT/shell/plugins/lock/LockView.qml" || die "LockView.qml lost the shake animation"
grep -q 'viewReady' "$FORK_OUT/shell/plugins/lock/LockView.qml" || die "LockView.qml lost viewReady"
printf 'lock shake patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 159: lock field shake on wrong password"
