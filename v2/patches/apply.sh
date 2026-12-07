#!/usr/bin/env bash
# Hexciri Phase 2 cutover compatibility shim (TEMPORARY, remove in Phase 4).
#
# Why this file exists: the pre-Phase 2 wrapper (hexciri-update-hexciri)
# installed on existing machines validates the synced repo by checking
# for v2/patches/apply.sh, in both the git path and the tarball fallback
# path. Phase 2 moved the patches to v2/patches-legacy/ and the runner
# to v2/units/apply.sh, so the old wrapper's check failed on the new
# tree, sync failed, the installer never ran, and the new wrapper was
# never installed. Chicken-and-egg on every machine (2026-12-07).
# This shim restores the path the old wrapper checks, so sync succeeds,
# the installer runs, and the new wrapper gets placed.
#
# What it does if executed: delegates to the combined runner
# (v2/units/apply.sh) with the same arguments and environment, so
# behavior is correct, not a silent no-op. The new install.sh never
# calls this file (it calls v2/units/apply.sh directly); the shim is
# only here for the old wrapper's existence check and as a safe
# fallback for anything that still invokes the old path.
#
# Removal: delete this file and the v2/patches/ directory in Phase 4,
# when the legacy dir is deleted and the old wrapper is gone from
# every machine. Do not delete it before then: machines that have
# not yet cut over still need it to sync.
set -euo pipefail
_SHIM_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
_COMBINED="$_SHIM_DIR/../units/apply.sh"
if [ ! -f "$_COMBINED" ]; then
  printf 'ERROR: %s\n' "v2/patches/apply.sh (Phase 2 shim): combined runner missing: $_COMBINED" >&2
  exit 1
fi
exec bash "$_COMBINED" "$@"
