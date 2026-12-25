#!/usr/bin/env bash
# Unit 211-hyprshot-handler: swap screenshot handler to prefer hyprshot.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-211}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

_CAP="$FORK_OUT/bin/hexciri-capture-screenshot"
[ -f "$_CAP" ] || unit_die "$UNIT_ID" "bin/hexciri-capture-screenshot missing"
chmod +x "$_CAP"
bash -n "$_CAP" || unit_die "$UNIT_ID" "bash -n failed"

# Mode coverage check.
grep -q 'hyprshot -m region' "$_CAP" || unit_die "$UNIT_ID" "region mode missing"
grep -q 'hyprshot -m window' "$_CAP" || unit_die "$UNIT_ID" "window mode missing"
grep -q 'grim -g' "$_CAP" || unit_die "$UNIT_ID" "grim fallback missing (scroll/fullscreen)"

# No leftover omasnap.
if grep -q 'omasnap' "$_CAP"; then unit_die "$UNIT_ID" "omasnap reference survived"; fi

info "  hyprshot-handler: screenshot handler swapped (region/window -> hyprshot, fullscreen/scroll -> grim)"
unset _CAP