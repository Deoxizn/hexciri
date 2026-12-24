#!/usr/bin/env bash
# Unit 25-snappier-shell-ui: Snappier shell UI, fewer subprocess forks (upstream #20126). (legacy patch 25).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-25}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Snappier shell UI, fewer subprocess forks (unit 25)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
bash -n "$FORK_OUT/bin/hexciri-powerprofiles-set" || die "bash -n failed on bin/hexciri-powerprofiles-set"
grep -q 'HEXCIRI_POWERPROFILES_LOCKED' "$FORK_OUT/bin/hexciri-powerprofiles-set" || die "powerprofiles-set lost the state lock"
grep -q 'apply_profile=1' "$FORK_OUT/bin/hexciri-powerprofiles-set" || die "powerprofiles-set lost inactive-source handling"
grep -q 'local available' "$FORK_OUT/bin/hexciri-powerprofiles-set" || die "powerprofiles-set lost exact profile matching"
grep -q 'pkcheck --action-id org.freedesktop.UPower.PowerProfiles.switch-profile' "$FORK_OUT/bin/hexciri-powerprofiles-set" || die "powerprofiles-set lost automatic restore retry"
bash -n "$FORK_OUT/bin/hexciri-powerprofiles-cycle" || die "bash -n failed on bin/hexciri-powerprofiles-cycle"
if command -v qmllint >/dev/null 2>&1; then
  for _f in shell/plugins/background/Background.qml shell/plugins/bar/widgets/Microphone.qml shell/plugins/bar/widgets/Tray.qml shell/plugins/bar/widgets/Workspaces.qml shell/plugins/menu/BarWidget.qml shell/plugins/panels/audio/Panel.qml shell/plugins/panels/power/Panel.qml shell/plugins/services/media/Service.qml shell/plugins/dock/Dock.qml; do
    qmllint "$FORK_OUT/$_f" || warn "qmllint reported issues on patched $_f (warning-only)"
  done
else
  info_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  snappier-shell-ui: in-process shell.toggle / Hyprland.dispatch, faster tray, bluez sinks (#20126)"
