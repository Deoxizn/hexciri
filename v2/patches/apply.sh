#!/usr/bin/env bash
# Hexciri Phase 2 cutover compatibility shim (PERMANENT fallback, kept by
# Devi's decision 2026-12-07: it lets old wrappers on machines that
# haven't updated yet sync the new tree. It costs nothing to keep.)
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
# What it does if executed: delegates to the units runner
# (v2/units/apply.sh) with the same arguments and environment, so
# behavior is correct, not a silent no-op. The new install.sh never
# calls this file (it calls v2/units/apply.sh directly); the shim is
# only here for the old wrapper's existence check and as a safe
# fallback for anything that still invokes the old path.
#
# Removal: do NOT delete this file or the v2/patches/ directory. Phase 4
# deleted the legacy dir (v2/patches-legacy/) but the shim stays
# permanently, in case other devices that haven't updated yet exist.
set -euo pipefail
_SHIM_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
_COMBINED="$_SHIM_DIR/../units/apply.sh"
if [ ! -f "$_COMBINED" ]; then
  printf 'ERROR: %s\n' "v2/patches/apply.sh (Phase 2 shim): units runner missing: $_COMBINED" >&2
  exit 1
fi
exec bash "$_COMBINED" "$@"
