#!/usr/bin/env bash
# Unit 180-greetd-fingerprint-login: fingerprint login at the greetd greeter (skip gate + PAM stack + greeter.qml edits) (legacy patch 180).
#
# Phase 4 shape: the staged files ship as files/ payloads (the runner's
# mirror subsumes the legacy install_new_file staging); the install.sh
# edits are folded into the committed install.sh, so run.sh only verifies
# their markers are present and never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-180}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
# The install.sh edits are folded into the committed install.sh;
# verify every folded marker is present (fail-stop, like the
# legacy anchor die, if a later install.sh change drops one).
_m='Greetd fingerprint hint (patch 180)'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
unset _m

_GREETER="$FORK_OUT/default/splash/ui/greeter.qml"
[ -f "$_GREETER" ] || die "default/splash/ui/greeter.qml not in FORK_OUT, patch 179 must run first"
[ -f "$FORK_OUT/etc/pam.d/hexciri-login" ] || die "etc/pam.d/hexciri-login not in FORK_OUT, patch 179 must run first"
CHANGED=0
step "Applying fingerprint login at the greetd greeter (unit 180)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$_GREETER" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Restore the executable bit the git push drops (93/56 precedent).
chmod +x "$FORK_OUT/bin/hexciri-greeter-fingerprint-skip"

# Syntax + shape checks: bash -n on the new bin, QML brace balance on the
# edited greeter, and the key paths on the staged files.
bash -n "$FORK_OUT/bin/hexciri-greeter-fingerprint-skip" || die "bash -n failed on patched bin/hexciri-greeter-fingerprint-skip"
_open=$(tr -cd '{' < "$_GREETER" | wc -c)
_close=$(tr -cd '}' < "$_GREETER" | wc -c)
[ "$_open" = "$_close" ] || die "unbalanced braces in $_GREETER ($_open open, $_close close)"
grep -q 'auth      requisite                   pam_faillock.so preauth silent' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service has no faillock preauth line"
grep -q 'pam_unix.so try_first_pass likeauth nullok' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service has no pam_unix-first line"
grep -q 'hexciri-greeter-fingerprint-skip' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service does not name the fingerprint skip gate"
grep -q 'pam_fprintd.so timeout=10 max-tries=1' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service has no pam_fprintd line"
grep -q 'auth      include                     greetd' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service lost its greetd include"
grep -q '/usr/share/hexciri/default/splash/login-session.env' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service does not point at /usr/share/hexciri/default/splash/login-session.env"
grep -q 'property var pending: null' "$_GREETER" || die "greeter.qml has no null pending sentinel"
grep -q 'Greetd.respond("")' "$_GREETER" || die "greeter.qml has no empty-answer fallback"
grep -q '/var/lib/hexciri/login/fingerprint' "$_GREETER" || die "greeter.qml does not read /var/lib/hexciri/login/fingerprint"
grep -q 'fprintd-list "$PAM_USER"' "$FORK_OUT/bin/hexciri-greeter-fingerprint-skip" || die "skip gate does not probe fprintd-list for \$PAM_USER"
if grep -rn '/usr/share/omarchy\|/var/lib/omarchy\|/run/omarchy\|omarchy-[a-z]' "$FORK_OUT/bin/hexciri-greeter-fingerprint-skip" "$FORK_OUT/etc/pam.d/hexciri-login" 2>/dev/null | grep -q .; then
  die "an omarchy-named path or bin survived the rename in the staged fingerprint files"
fi
info "  greetd-fingerprint-login: fingerprint skip gate + PAM stack staged, greeter.qml fingerprint edits applied"
