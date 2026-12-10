#!/usr/bin/env bash
# Unit 187-update-sudo-reauth: re-authenticate sudo when update
# authorization expires (upstream PR #21879).
#
# When sudo authorization dies mid-update (NTP clock step, or a package
# upgrade revoking the temporary passwordless sudoers grant), the
# keepalive used to exit silently and later privileged steps (e.g.
# migrations) failed. Now the loss is recorded, a warning plus a
# critical sticky desktop notification is sent, and the update
# re-authenticates at privileged step boundaries instead of failing
# later. The notification is dismissed once re-authenticated or on exit.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-187}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying sudo re-authentication on lost update authorization (unit 187)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
info "  patch 187: sudo re-authentication when update authorization expires (keepalive loss recorded, sticky notification, ensure at step boundaries)"
