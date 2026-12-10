#!/usr/bin/env bash
# Unit 192-greetd-session-class: restore XDG_SESSION_CLASS=user for
# greetd sessions (upstream PR #22512). greetd clears the session class
# after PAM, so uwsm never exports it to the user manager and services
# that check it (e.g. localsearch-3.service) are skipped. One export
# line in default/splash/login-session, before the uwsm exec, fixes it.
#
# The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-192}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Restoring XDG_SESSION_CLASS=user for greetd sessions (unit 192)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited file.
bash -n "$FORK_OUT/default/splash/login-session" || die "bash -n failed on patched default/splash/login-session"
info "  greetd session: XDG_SESSION_CLASS=user restored for uwsm"
