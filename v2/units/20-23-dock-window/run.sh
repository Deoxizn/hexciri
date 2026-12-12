#!/usr/bin/env bash
# Unit 20-23-dock-window: Dock window matching + lock PAM hardening (legacy patches 20 + 23).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-20}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying dock window matching + lock PAM hardening (unit 20-23)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited files. They are QML, not bash, so bash -n would
# fail on them by construction and is deliberately not used here. qmllint
# cannot resolve the qs.* imports outside the running shell, so it is
# warning-only.
if command -v qmllint >/dev/null 2>&1; then
  for _f in shell/plugins/background/Background.qml shell/plugins/bar/widgets/Indicators.qml shell/plugins/dock/Dock.qml shell/plugins/lock/Service.qml shell/plugins/panels/tailscale/Panel.qml shell/plugins/panels/tailscale/Service.qml shell/plugins/panels/wifiqr/Panel.qml; do
    qmllint "$FORK_OUT/$_f" || warn "qmllint reported issues on patched $_f (warning-only)"
  done
else
  warn_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  dock-window + lock-pam-hardening: dock restores minimized windows in-process with no_anim unset (#20126 helper + #20344 bringForward + #19970 hex validation); PAM password attempts settle once (#19970; merged: 23's bringForward validation is folded into 20's bringForward, so the pair is bare-probe idempotent)"
