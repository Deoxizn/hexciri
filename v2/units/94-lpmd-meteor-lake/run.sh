#!/usr/bin/env bash
# Unit 94-lpmd-meteor-lake: intel-lpmd Meteor Lake WLT profile (legacy patch 94).
#
# Phase 2 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/*.py); run.sh only wires argv and the
# validations. The install.sh half of the patch is folded into the
# committed base install.sh, so run.sh never touches install.sh
# itself; the patch-130 install.sh block is folded into the base, and run.sh only verifies its marker is present..
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-94}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying intel-lpmd Meteor Lake WLT (unit 94)"
_lpmd="$FORK_OUT/install/hardware/intel/lpmd.sh"
_xml="$FORK_OUT/etc/intel_lpmd/hexciri-mtl.xml"
[ -f "$_lpmd" ] || unit_die "$UNIT_ID" "install/hardware/intel/lpmd.sh not found in fork tree (patch 90 stages it)"
# Per-file skip, as in the legacy patch: the python block dies
# on an already-edited tail (its anchor is gone after the edit).
if grep -q '10-hexciri-mtl.conf' "$_lpmd" 2>/dev/null; then
  printf 'lpmd meteor lake drop-in already present, skipping\n'
else
  python3 "$UNIT_DIR/edits/lpmd.py" "$_lpmd" || unit_die "$UNIT_ID" "edits/lpmd.py failed"
  bash -n "$_lpmd" || unit_die "$UNIT_ID" "bash -n failed on install/hardware/intel/lpmd.sh"
fi
python3 "$UNIT_DIR/edits/validate-xml.py" "$_xml" || unit_die "$UNIT_ID" "hexciri-mtl.xml failed validation"
grep -qF '# Patch 130: run lpmd.sh at install time (fresh-install gap)' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the patch-130 lpmd.sh invocation"
