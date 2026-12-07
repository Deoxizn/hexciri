#!/usr/bin/env bash
# Unit 153-logind-clamshell: Logind clamshell rework: wholesale replace of both monitor-watch bins (upstream #20692). (legacy patch 153).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-153}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
grep -q 'HEXCIRI_MONITOR_WATCH_PGID\|HEXCIRI_CLAMSHELL_BACKSTOP' "$FORK_OUT/bin/hexciri-hyprland-monitor-watch" || die "monitor-watch lost the logind env names"
bash -n "$FORK_OUT/bin/hexciri-hyprland-monitor-watch" || die "hexciri-hyprland-monitor-watch fails bash -n"
bash -n "$FORK_OUT/bin/hexciri-hyprland-monitor-external-active" || die "hexciri-hyprland-monitor-external-active fails bash -n"

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  patch 153: logind clamshell rework (wholesale replace of both bins; tests skipped)"
