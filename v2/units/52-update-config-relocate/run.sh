#!/usr/bin/env bash
# Unit 52-update-config-relocate: Update > Config moved to Setup > Config as Factory Reset + All configs row. (legacy patch 52).
#
# Phase 3 shape: the extracted python block below is verbatim from
# the legacy patch (edits/edit.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-52}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying Update > Config moved to Setup > Config as Factory Reset + All configs row (unit 52)"
python3 "$UNIT_DIR/edits/edit.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/edit.py failed"

