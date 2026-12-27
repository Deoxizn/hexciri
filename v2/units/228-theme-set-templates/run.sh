#!/usr/bin/env bash
# Unit 228-theme-set-templates: port of upstream PR #8720 (session 2b).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-228}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-theme-set-templates"
bash -n "$FORK_OUT/bin/hexciri-theme-set-templates" || unit_die "$UNIT_ID" "bash -n failed"

info "  theme-set-templates: bin staged"
unset _b