#!/usr/bin/env bash
# Unit 203-hibernate-swap-only: keep the hibernation swapfile for hibernating
# only (upstream PR #22995).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-203}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying hibernation swapfile kept for hibernate only (unit 203)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  rm -f "$_PY_OUT"
done
unset _b

for _f in hexciri-hibernation-setup hexciri-hibernation-remove hexciri-hibernation-available hexciri-hibernation-encrypted; do
  bash -n "$FORK_OUT/bin/$_f" || die "bash -n failed on patched $_f"
done
unset _f

_svc="$FORK_OUT/etc/systemd/system/hexciri-hibernate-swap.service"
[ -f "$_svc" ] || die "hexciri-hibernate-swap.service missing from file payload"
grep -q '^RequiredBy=systemd-hibernate.service systemd-hybrid-sleep.service systemd-suspend-then-hibernate.service$' "$_svc" ||
  die "hibernate-swap.service lost its RequiredBy wiring"
grep -q 'swapoff /swap/swapfile' "$_svc" || die "hibernate-swap.service lost its swapoff"
grep -q '^Environment=SYSTEMD_BYPASS_HIBERNATION_MEMORY_CHECK=1$' \
  "$FORK_OUT/etc/systemd/system/systemd-logind.service.d/10-hexciri-hibernate-swap.conf" ||
  die "logind drop-in lost the hibernation memory-check bypass"
grep -q 'use_swapfile_only_for_hibernation' "$FORK_OUT/bin/hexciri-hibernation-setup" ||
  die "hibernation setup does not keep the swapfile for hibernate"
grep -q 'hexciri-hibernate-swap.service' "$FORK_OUT/bin/hexciri-hibernation-remove" ||
  die "hibernation remove does not clean up the hibernate-swap unit"

info "  patch 203: hibernation swapfile is noauto and turns on only to hibernate (#22995)"
