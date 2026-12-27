#!/usr/bin/env bash
# Unit 226-theme-color: port of upstream PR #8720 (theme-color).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-226}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-theme-color"
bash -n "$FORK_OUT/bin/hexciri-theme-color" || unit_die "$UNIT_ID" "bash -n failed"

# theme.toml fallback present
grep -q 'hexciri-theme-unpack --colors' "$FORK_OUT/bin/hexciri-theme-color" || unit_die "$UNIT_ID" "theme.toml fallback missing"

info "  theme-color: bin staged"
unset _b