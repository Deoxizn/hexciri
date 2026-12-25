#!/usr/bin/env bash
# Unit 216-tpm-wait: port of upstream PR #24632.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-216}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

for f in "$FORK_OUT/etc/systemd/system/dev-tpm0.device.d/10-hexciri.conf" \
         "$FORK_OUT/etc/systemd/system/dev-tpmrm0.device.d/10-hexciri.conf"; do
  [ -f "$f" ] || unit_die "$UNIT_ID" "$(basename $f) missing"
done

info "  tpm-wait: 10s JobRunningTimeoutSec for dev-tpm0/rm0"
unset _b