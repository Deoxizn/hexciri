#!/usr/bin/env bash
# Unit 146-high-memory-cap: high-memory cap unit (upstream #20437) (legacy patch 146).
#
# Phase 2 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/*.py); run.sh only wires argv and the
# validations. The install.sh half of the patch is folded into the
# committed base install.sh, so run.sh never touches install.sh
# itself; the two install.sh _once calls in the python block skip against a scratch copy of the new base install.sh..
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-146}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying the high-memory cap (unit 146)"
_tmp_inst="$(mktemp -d)"
cp "$INSTALLER_DIR/install.sh" "$_tmp_inst/install.sh"
python3 "$UNIT_DIR/edits/edit.py" "$FORK_OUT" "$_tmp_inst" || unit_die "$UNIT_ID" "edits/edit.py failed"
rm -rf "$_tmp_inst"
bash -n "$FORK_OUT/bin/hexciri-apply-high-memory" || die "bash -n failed on hexciri-apply-high-memory"
grep -q '^ExecStart=/usr/share/hexciri/bin/hexciri-apply-high-memory$' "$FORK_OUT/default/systemd/system/hexciri-high-memory.service" || die "high-memory unit ExecStart is not /usr/share/hexciri/bin/hexciri-apply-high-memory"
grep -q '^ConditionMemory=>=56G$' "$FORK_OUT/default/systemd/system/hexciri-high-memory.service" || die "high-memory unit lost ConditionMemory>=56G"
grep -q '^Wants=hexciri-high-memory.service$' "$FORK_OUT/etc/systemd/system/user@.service.d/20-hexciri-memory.conf" || die "20-hexciri-memory.conf lost Wants=hexciri-high-memory.service"
grep -q '^MemoryLow=768M$' "$FORK_OUT/etc/systemd/system/user@.service.d/20-hexciri-memory.conf" || die "20-hexciri-memory.conf lost MemoryLow=768M (patch 62)"
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on patched install.sh"
if grep -r 'omarchy' "$FORK_OUT/bin/hexciri-apply-high-memory" "$FORK_OUT/default/systemd/system/hexciri-high-memory.service" 2>/dev/null; then
  die "upstream 'omarchy' reference survived in the high-memory files"
fi
