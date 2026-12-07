#!/usr/bin/env bash
# Unit 123-dock-rework: dock rework (21 fork edits) (legacy patch 123).
#
# Phase 2 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/*.py); run.sh only wires argv and the
# validations. The install.sh half of the patch is folded into the
# committed base install.sh, so run.sh never touches install.sh
# itself; the one install.sh edit (refresh-dock allowlist) is folded into the base..
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-123}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying the dock rework (unit 123: 21 fork edits)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  python3 "$_b" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"
done
unset _b
