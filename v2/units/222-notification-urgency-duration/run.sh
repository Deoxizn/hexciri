#!/usr/bin/env bash
# Unit 222-notification-urgency-duration: port of upstream PR #24503 (partial).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-222}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-notification-send"
bash -n "$FORK_OUT/bin/hexciri-notification-send" || unit_die "$UNIT_ID" "bash -n failed"

grep -q 'expire_timeout == -1' "$FORK_OUT/bin/hexciri-notification-send" || unit_die "$UNIT_ID" "urgency default missing"

info "  notification-urgency-duration: bin updated"
unset _b