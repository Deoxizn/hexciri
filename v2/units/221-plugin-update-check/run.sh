#!/usr/bin/env bash
# Unit 221-plugin-update-check: port of upstream PR #24338.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-221}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-plugin-update"
bash -n "$FORK_OUT/bin/hexciri-plugin-update" || unit_die "$UNIT_ID" "bash -n failed"
grep -qF 'local branch fetch_ref' "$FORK_OUT/bin/hexciri-plugin-update" || unit_die "$UNIT_ID" "plugin-update lost checked-out branch fetch in update_one"
! grep -qF 'fetch --quiet origin HEAD' "$FORK_OUT/bin/hexciri-plugin-update" || unit_die "$UNIT_ID" "plugin-update still fetches origin HEAD"

# --check smoke test (best-effort, skip if no plugins).
if [ -d "$HOME/.config/hexciri/plugins" ]; then
  "$FORK_OUT/bin/hexciri-plugin-update" --check >/dev/null 2>&1 || true
fi

info "  plugin-update-check: bin/hexciri-plugin-update updated"
unset _b