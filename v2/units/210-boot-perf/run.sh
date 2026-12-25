#!/usr/bin/env bash
# Unit 210-boot-perf: boot performance drop-ins.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-210}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

for f in "$FORK_OUT/etc/systemd/system/systemd-user-sessions.service.d/10-hexciri-no-network-wait.conf" \
         "$FORK_OUT/etc/systemd/system.conf.d/10-hexciri-timeout.conf" \
         "$FORK_OUT/etc/systemd/user.conf.d/10-hexciri-timeout.conf"; do
  [ -f "$f" ] || unit_die "$UNIT_ID" "$(basename $f) missing"
done

info "  boot-perf: network-wait drop-in + 5s shutdown timeouts staged"
unset _b