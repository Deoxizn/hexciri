#!/usr/bin/env bash
# Unit 155-workspace-layouts: Workspace layout cycle dwindle, floating, scrolling (upstream #20769 port, anchor edits). (legacy patch 155).
#
# Phase 3 shape: the extracted python block below is verbatim from
# the legacy patch (edits/edit.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-155}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying Workspace layout cycle dwindle, floating, scrolling (unit 155)"
python3 "$UNIT_DIR/edits/edit.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/edit.py failed"
grep -q 'dwindle) NEW_MODE=floating' "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-toggle" || die "toggle lost dwindle->floating"
grep -q 'floating) NEW_MODE=scrolling' "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-toggle" || die "toggle lost floating->scrolling"
bash -n "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-toggle" || die "layout-toggle fails bash -n"
bash -n "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-default" || die "layout-default fails bash -n"
bash -n "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-current" || die "layout-current fails bash -n"
