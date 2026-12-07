#!/usr/bin/env bash
# Unit 51-search-provider: Setup > Config themes-list row + Update sync rows; search-provider picker removed. (legacy patch 51).
#
# Phase 3 shape: the extracted python block below is verbatim from
# the legacy patch (edits/edit.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-51}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying Setup > Config themes-list row + Update sync rows; search-provider picker removed (unit 51)"
python3 "$UNIT_DIR/edits/edit.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/edit.py failed"

