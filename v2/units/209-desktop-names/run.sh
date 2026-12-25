#!/usr/bin/env bash
# Unit 209-desktop-names: friendly .desktop Name fields for hyprsm/hyprcalc.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-209}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-fix-desktop-names"

# Validate .desktop files.
for f in "$FORK_OUT/usr/share/applications/hyprsm.desktop" "$FORK_OUT/usr/share/applications/hyprcalc.desktop"; do
  [ -f "$f" ] || unit_die "$UNIT_ID" "$(basename $f) missing"
  grep -q '^Name=Hypr ' "$f" || unit_die "$UNIT_ID" "$(basename $f) Name not updated"
done

# Validate hook.
[ -f "$FORK_OUT/usr/share/libalpm/hooks/90-hexciri-desktop-names.hook" ] || unit_die "$UNIT_ID" "hook missing"

bash -n "$FORK_OUT/bin/hexciri-fix-desktop-names" || unit_die "$UNIT_ID" "bash -n failed"

info "  desktop-names: hyprsm/hyprcalc .desktop Name fields set"
unset _b