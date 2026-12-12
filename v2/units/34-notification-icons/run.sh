#!/usr/bin/env bash
# Unit 34-notification-icons: Notification icons resolve through the app index (PR #20038). (legacy patch 34).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-34}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Notification icons resolve through the app index (unit 34)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited files. Icons.js is a QML-JS library module,
# so node --check runs on a temp copy with its `.pragma library` /
# `.import` lines stripped (valid QML-JS, invalid plain JS); Toast.qml
# is QML (qmllint when present, warning only). bash -n would fail on
# both by construction and is deliberately not used here.
_tmp_icons="$(mktemp --suffix=.js)"
trap 'rm -f "$_tmp_icons"' EXIT
sed '/^\.pragma/d;/^\.import/d' "$FORK_OUT/shell/plugins/notifications/Icons.js" > "$_tmp_icons"
node --check "$_tmp_icons" || die "node --check failed on patched Icons.js (QML pragma lines stripped)"
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/notifications/Toast.qml" || warn "qmllint reported issues on patched Toast.qml (missing Quickshell imports also trip it; see output above)"
else
  info_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  notification-icons: newly installed app icons appear without a shell restart (PR #20038)"
