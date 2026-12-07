#!/usr/bin/env bash
# Unit 134-thpm-heroic-hook: THPM Heroic symlink hook (legacy patch 134).
#
# Phase 1 shape (transitional): the hook file is bridged into its legacy
# location (v2/hexciri-theme-hook-heroic.sh) and the three install.sh
# edits are applied with edit_file, byte-identical to the legacy patch.
# Phase 2: the base hook loop scans hooks/ directly (no bridge, no
# deployment-loop splice), and the heroic-enable step moves to steps/.
# The fingerprint-list edit dies with the fingerprint mechanism itself.
# anchor_edit = true (see unit.toml).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"

step "Adding the Heroic theme hook (unit 134)"
# 1. Bridge the hook into the legacy location until the base loop
#    scans hooks/ (Phase 2). Strict: a hand-edited repo copy dies
#    instead of being silently overwritten (legacy patch semantics).
install_file_strict "$UNIT_DIR/hooks/23-hexciri-heroic" "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-heroic.sh" 755

step "Wiring the Heroic hook into install.sh (unit 134)"
# 2a. Fingerprint list: add the hook file after the zed hook.
edit_file "$INSTALLER_DIR/install.sh" \
  "$UNIT_DIR/edits/2a-fingerprint-anchor.txt" \
  "$UNIT_DIR/edits/2a-fingerprint-replacement.txt" \
  '"$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-heroic.sh"'
# 2b. Deployment loop: deploy as 23-hexciri-heroic after 22-hexciri-zed.
edit_file "$INSTALLER_DIR/install.sh" \
  "$UNIT_DIR/edits/2b-deployment-anchor.txt" \
  "$UNIT_DIR/edits/2b-deployment-replacement.txt" \
  '"hexciri-theme-hook-heroic.sh:23-hexciri-heroic"'
# 2c. Enable THPM heroic next to steam, only when Heroic is installed.
edit_file "$INSTALLER_DIR/install.sh" \
  "$UNIT_DIR/edits/2c-heroic-enable-anchor.txt" \
  "$UNIT_DIR/edits/2c-heroic-enable-replacement.txt" \
  '# Enable THPM heroic here, not in the THPM step:'

# Validation (same checks as legacy patch 134).
bash -n "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-heroic.sh" || unit_die "${UNIT_ID:-134}" "bash -n failed on v2/hexciri-theme-hook-heroic.sh"
bash -n "$INSTALLER_DIR/install.sh" || unit_die "${UNIT_ID:-134}" "install.sh fails bash -n after the unit 134 edits"
grep -Fq 'hexciri-theme-hook-heroic.sh:23-hexciri-heroic' "$INSTALLER_DIR/install.sh" || unit_die "${UNIT_ID:-134}" "install.sh lost the 23-hexciri-heroic deployment"
grep -Fq '"$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-heroic.sh"' "$INSTALLER_DIR/install.sh" || unit_die "${UNIT_ID:-134}" "install.sh fingerprint list lost the Heroic hook"
grep -Fq 'thpm enable heroic' "$INSTALLER_DIR/install.sh" || unit_die "${UNIT_ID:-134}" "install.sh lost the thpm enable heroic step"
grep -Fq '# Hexciri v2 theme hook 23: Heroic Games Launcher.' "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-heroic.sh" || unit_die "${UNIT_ID:-134}" "hook file lost the patch 134 marker"
info "  unit 134: Heroic theme hook 23 added (symlinks thpm-heroic.css into Heroic themes; thpm enable heroic when installed)"
