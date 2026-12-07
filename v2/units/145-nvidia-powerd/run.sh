#!/usr/bin/env bash
# Unit 145-nvidia-powerd: enable nvidia-powerd Dynamic Boost on supported
# NVIDIA laptops (legacy patch 145, upstream #20937).
#
# Phase 1 shape (transitional): the enable step is spliced into
# install.sh with edit_file, byte-identical to the legacy patch.
# Phase 2: the step moves to steps/10-enable-powerd.sh and the splice
# is removed with it. anchor_edit = true (see unit.toml).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"

step "Enabling nvidia-powerd Dynamic Boost on supported NVIDIA laptops (unit 145, upstream #20937)"
edit_file "$INSTALLER_DIR/install.sh" \
  "$UNIT_DIR/edits/anchor.txt" \
  "$UNIT_DIR/edits/replacement.txt" \
  "# --- nvidia-powerd Dynamic Boost (upstream #20937, patch 145) ---"

# Validation (same checks as legacy patch 145).
bash -n "$INSTALLER_DIR/install.sh" || unit_die "${UNIT_ID:-145}" "bash -n failed on patched install.sh"
grep -q 'nvidia-powerd.service' "$INSTALLER_DIR/install.sh" || unit_die "${UNIT_ID:-145}" "install.sh lost the nvidia-powerd step"
info "  unit 145: nvidia-powerd Dynamic Boost enabled on supported NVIDIA laptops (upstream #20937)"
