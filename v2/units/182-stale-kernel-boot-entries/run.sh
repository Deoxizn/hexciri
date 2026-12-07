#!/usr/bin/env bash
# Unit 182-stale-kernel-boot-entries: prune stale kernel boot entries (legacy patch 182).
#
# Phase 3 shape: files-only unit (39-lid-external-power precedent): the
# helper bin ships as a files/bin/ payload (the mirror subsumes the
# staging); the installer prune step was already folded into the
# committed installer, so there is no run.sh edit work. The chmod + the
# bash -n below are the 93 precedent: push-files cannot set the exec
# bit, so a 644-mirrored bin would fail the installer's [ -x ] guard;
# deployment chmods bin/* +x anyway, this only matters for the fork tree.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-182}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
bash -n "$FORK_OUT/bin/hexciri-boot-prune-stale-kernels" || die "bash -n failed on hexciri-boot-prune-stale-kernels"
chmod +x "$FORK_OUT/bin/hexciri-boot-prune-stale-kernels"
info "  stale kernel prune: orphaned kernels pruned on update, reinstall-kernels can no longer resurrect them (patch 182)"
