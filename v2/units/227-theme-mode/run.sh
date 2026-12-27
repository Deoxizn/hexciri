#!/usr/bin/env bash
# Unit 227-theme-mode: port of upstream PR #8720 (theme-mode).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-227}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-theme-mode"
bash -n "$FORK_OUT/bin/hexciri-theme-mode" || unit_die "$UNIT_ID" "bash -n failed"

# legacy no-op test: no theme.toml -> exits 1 (no mode)
_tmp=$(mktemp -d)
mkdir -p "$_tmp/current/theme"
HEXCIRI_PATH="$FORK_OUT" "$FORK_OUT/bin/hexciri-theme-mode" light >/dev/null 2>&1 && unit_die "$UNIT_ID" "legacy (no theme.toml) should fail" || true
rm -rf "$_tmp"

info "  theme-mode: bin staged"
unset _b