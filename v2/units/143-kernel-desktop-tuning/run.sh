#!/usr/bin/env bash
# Unit 143-kernel-desktop-tuning: kernel desktop tuning (sysctl + THP defrag) (legacy patch 143).
#
# Phase 2 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/*.py); run.sh only wires argv and the
# validations. The install.sh half of the patch is folded into the
# committed base install.sh, so run.sh never touches install.sh
# itself; the three install.sh _once calls in the python block skip against a scratch copy of the new base install.sh, which already carries the folds..
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-143}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying kernel desktop tuning (unit 143)"
_PY_OUT="$(mktemp)"
INSTALLER_DIR="$INSTALLER_DIR" python3 "$UNIT_DIR/edits/block00.py" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/block00.py failed"; }
cat "$_PY_OUT"
rm -f "$_PY_OUT"
# Scratch INSTALLER_DIR: the python block takes (FORK_OUT,
# INSTALLER_DIR) and runs _once calls against install.sh. The
# real install.sh already carries the folds, so the calls skip;
# a scratch copy keeps the unit from ever writing the real file.
_tmp_inst="$(mktemp -d)"
cp "$INSTALLER_DIR/install.sh" "$_tmp_inst/install.sh"
python3 "$UNIT_DIR/edits/edit.py" "$FORK_OUT" "$_tmp_inst" || unit_die "$UNIT_ID" "edits/edit.py failed"
rm -rf "$_tmp_inst"
grep -q '^-kernel.split_lock_mitigate = 0$' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" || die "desktop sysctl conf lost split_lock_mitigate"
grep -q '^fs.aio-max-nr = 1048576$' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" || die "desktop sysctl conf lost fs.aio-max-nr"
if grep -q '^net.ipv4.tcp_notsent_lowat' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf"; then
  die "desktop sysctl conf still sets retired tcp_notsent_lowat"
fi
[ -f "$FORK_OUT/default/systemd/system/plocate-updatedb.service.d/10-hexciri.conf" ] || die "plocate prune drop-in missing"
grep -q 'omarchy' "$FORK_OUT/default/systemd/system/plocate-updatedb.service.d/10-hexciri.conf" && die "upstream omarchy name leaked into plocate drop-in"
grep -qF -- '--add-prunenames ".snapshots node_modules .pnpm-store .turbo .next .nuxt .venv __pycache__ .pytest_cache .mypy_cache .ruff_cache"' "$FORK_OUT/default/systemd/system/plocate-updatedb.service.d/10-hexciri.conf" || die "plocate drop-in lost dev cache prune names"
grep -qF -- '--add-prunepaths "/var/lib/docker /var/lib/containerd"' "$FORK_OUT/default/systemd/system/plocate-updatedb.service.d/10-hexciri.conf" || die "plocate drop-in lost docker/containerd prune paths"
grep -q '^vm.stat_interval = 10$' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" || die "desktop sysctl conf lost vm.stat_interval"
grep -q '^net.ipv4.tcp_wmem = 4096 16384 16777216$' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" || die "desktop sysctl conf lost tcp_wmem"
if grep -q '^vm[./]compaction_proactiveness[[:space:]]*=' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf"; then
  die "desktop sysctl conf sets compaction_proactiveness, #20749 says it stays at the kernel default"
fi
grep -q '^w! /sys/kernel/mm/transparent_hugepage/khugepaged/defrag - - - - 0$' "$FORK_OUT/etc/tmpfiles.d/hexciri-thp.conf" || die "THP conf lost khugepaged/defrag=0"
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on patched install.sh"
if grep -r 'omarchy' "$FORK_OUT/etc/sysctl.d/99-hexciri-desktop.conf" 2>/dev/null; then
  die "upstream 'omarchy' reference survived in the desktop sysctl conf"
fi
