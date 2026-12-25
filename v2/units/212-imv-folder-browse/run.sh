#!/usr/bin/env bash
# Unit 212-imv-folder-browse: imv folder-browse wrapper + .desktop override.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-212}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-imv" "$FORK_OUT/bin/hexciri-fix-imv-desktop"

for f in "$FORK_OUT/bin/hexciri-imv" "$FORK_OUT/bin/hexciri-fix-imv-desktop" \
         "$FORK_OUT/usr/share/applications/imv.desktop" \
         "$FORK_OUT/usr/share/libalpm/hooks/90-hexciri-imv.desktop.hook"; do
  [ -f "$f" ] || unit_die "$UNIT_ID" "$(basename $f) missing"
done

bash -n "$FORK_OUT/bin/hexciri-imv" || unit_die "$UNIT_ID" "bash -n failed on hexciri-imv"
bash -n "$FORK_OUT/bin/hexciri-fix-imv-desktop" || unit_die "$UNIT_ID" "bash -n failed"

grep -q 'Exec=hexciri-imv %F' "$FORK_OUT/usr/share/applications/imv.desktop" || unit_die "$UNIT_ID" "desktop Exec not updated"

info "  imv-folder-browse: wrapper + .desktop override staged"
unset _b