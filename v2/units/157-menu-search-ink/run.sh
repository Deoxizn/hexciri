#!/usr/bin/env bash
# Unit 157-menu-search-ink: Menu search ranking + icon ink centering (upstream #21612/#10457/#21214 port, anchor edits). (legacy patch 157).
#
# Phase 3 shape: the extracted python block below is verbatim from
# the legacy patch (edits/edit.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-157}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying Menu search ranking + icon ink centering (unit 157)"
python3 "$UNIT_DIR/edits/edit.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/edit.py failed"
python3 "$UNIT_DIR/edits/block00.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block00.py failed"
python3 "$UNIT_DIR/edits/block01.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block01.py failed"
grep -q 'MenuModel.cardWidth(root.menuConfig.width' "$FORK_OUT/shell/plugins/menu/Menu.qml" || die "Menu.qml lost menu.width handling"
grep -q 'profiles=(); current=' "$FORK_OUT/shell/plugins/menu/Menu.qml" || die "Menu.qml lost the single-call power profile provider"
grep -q 'hexciri-powerprofiles-list --active-state 2>/dev/null' "$FORK_OUT/shell/plugins/menu/Menu.qml" || die "Menu.qml power provider lost --active-state"
grep -q 'hexciri-powerprofiles-list --active-state 2>/dev/null); for p' "$FORK_OUT/shell/plugins/menu/Menu.qml" || die "Menu.qml power provider script mismatch"
if ! grep -A 3 '"power-profiles": {' "$FORK_OUT/shell/plugins/menu/Menu.qml" | grep -q 'volatile: true'; then die "Menu.qml power-profiles provider lost volatile"; fi
grep -q 'termPrefixesWord' "$FORK_OUT/shell/plugins/menu/MenuModel.js" || die "MenuModel.js lost termPrefixesWord"
grep -q 'important' "$FORK_OUT/shell/plugins/menu/MenuModel.js" || die "MenuModel.js lost important"
grep -q '"important":true' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || die "hexciri-menu.jsonc lost important on update.hexciri"
grep -q 'iconMetrics' "$FORK_OUT/shell/plugins/menu/Menu.qml" || die "Menu.qml lost the icon ink centering"
node --check "$FORK_OUT/shell/plugins/menu/MenuModel.js" || die "MenuModel.js fails node --check"
