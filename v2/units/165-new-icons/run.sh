#!/usr/bin/env bash
# Unit 165-new-icons: 128 new app icon templates + thinkingmachines agent assets (upstream #21094/#21092). (legacy patch 165).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-165}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
_tpl_arcade=$(ls "$FORK_OUT/icons/arcade/"*.svg.tpl 2>/dev/null | wc -l)
_tpl_paper=$(ls "$FORK_OUT/icons/papercraft/"*.svg.tpl 2>/dev/null | wc -l)
[ "$_tpl_arcade" -ge "140" ] || die "expected at least 140 arcade templates, found $_tpl_arcade"
[ "$_tpl_paper" -ge "140" ] || die "expected at least 140 papercraft templates, found $_tpl_paper"
[ -f "$FORK_OUT/shell/plugins/agents/assets/thinkingmachines.svg" ] || die "thinkingmachines.svg missing"
[ -f "$FORK_OUT/shell/plugins/agents/assets/thinkingmachines-light.svg" ] || die "thinkingmachines-light.svg missing"
[ -f "$FORK_OUT/icons/arcade/hexciri-models-deepseek-logo.svg.tpl" ] || die "hexciri-models-deepseek-logo template missing"
if grep -rq 'omarchy' "$FORK_OUT/icons/arcade/hexciri-models-"*.svg.tpl "$FORK_OUT/shell/plugins/agents/assets/thinkingmachines"*.svg; then
  die "upstream 'omarchy' reference survived in a new icon"
fi

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  patch 165: new icons (78 + 50 templates, thinkingmachines assets; models-launchers + theme-set-icons fallback hunks skipped, no fork target)"
