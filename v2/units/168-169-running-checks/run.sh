#!/usr/bin/env bash
# Unit 168-169-running-checks: Restart the browser after installing 1Password + running checks under hexciri-runs-* (legacy patches 168 + 169).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-168}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying 1Password browser restart + running checks (unit 168-169)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Wave 13 fix (93 precedent in Wave 5): push-files lands files/
# payloads as 644 in git, so the runner's mirror installs these bins
# non-executable; legacy install_new_file installed them 755. Restore
# the bits before the validation below (deployment chmods bin/* +x
# anyway; this only matters at patch time). runs-browser is created by
# 169's rename with 0755, but the mirror lands it 644 in git, so the
# chmod keeps the [ -x ] validation below green from a fresh clone.
chmod +x "$FORK_OUT/bin/hexciri-runs-browser"
chmod +x "$FORK_OUT/bin/hexciri-runs-dropbox"
chmod +x "$FORK_OUT/bin/hexciri-runs-tailscale"
chmod +x "$FORK_OUT/bin/hexciri-runs-hyprsunset"
# --- validation ---
for _bin in hexciri-runs-browser hexciri-runs-dropbox hexciri-runs-tailscale hexciri-runs-hyprsunset hexciri-restart-browser hexciri-install-service-1password hexciri-update hexciri-bar hexciri-toggle-nightlight; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
[ -f "$FORK_OUT/bin/hexciri-running-browser" ] && die "hexciri-running-browser still in FORK_OUT, rename did not remove it"
[ -x "$FORK_OUT/bin/hexciri-runs-browser" ] || die "hexciri-runs-browser is not executable"
[ -x "$FORK_OUT/bin/hexciri-runs-dropbox" ] || die "hexciri-runs-dropbox is not executable"
[ -x "$FORK_OUT/bin/hexciri-runs-tailscale" ] || die "hexciri-runs-tailscale is not executable"
[ -x "$FORK_OUT/bin/hexciri-runs-hyprsunset" ] || die "hexciri-runs-hyprsunset is not executable"
grep -q 'hexciri-runs-$service' "$FORK_OUT/bin/hexciri-bar" || die "bar lost the runs-\$service check"
grep -q 'hexciri-runs-browser' "$FORK_OUT/bin/hexciri-install-service-1password" || die "1password lost the runs-browser check"
grep -q 'hexciri-runs-browser' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser lost the runs-browser check"
grep -q 'hexciri-runs-hyprsunset' "$FORK_OUT/bin/hexciri-toggle-nightlight" || die "toggle-nightlight lost the runs-hyprsunset check"
grep -q 'hexciri-runs-hyprsunset' "$FORK_OUT/shell/plugins/services/nightlight/Service.qml" || die "nightlight Service.qml lost the runs-hyprsunset check"
grep -q "browsers='chrome|chromium|brave|msedge|firefox'" "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser v2 lost the browser process list"
grep -q -- '--force) reopen=1' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser v2 lost the --force flag"
grep -q 'hexciri-restart-browser --quiet || true' "$FORK_OUT/bin/hexciri-update" || die "update lost the || true on the restart call"
grep -q 'hexciri-restart-browser --force' "$FORK_OUT/bin/hexciri-install-service-1password" || die "1password lost the --force restart"
if grep -q 'unit=hexciri-browser-prewarm.service' "$FORK_OUT/bin/hexciri-restart-browser"; then
  die "restart-browser still has the v1 unit line, v2 rewrite did not land"
fi
if grep -q 'hexciri-running-browser' "$FORK_OUT/bin/hexciri-install-service-1password" "$FORK_OUT/bin/hexciri-restart-browser"; then
  die "a caller still uses the old hexciri-running-browser name"
fi
if grep -q 'hexciri-installed-service' "$FORK_OUT/bin/hexciri-bar"; then
  die "bar still uses the old hexciri-installed-service name"
fi
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-runs-browser" "$FORK_OUT/bin/hexciri-runs-dropbox" "$FORK_OUT/bin/hexciri-runs-tailscale" "$FORK_OUT/bin/hexciri-runs-hyprsunset" "$FORK_OUT/bin/hexciri-restart-browser"; then
  die "upstream 'omarchy' reference survived in a running-checks file"
fi
info "  patch 168+169: restart the browser after installing 1Password + running checks under hexciri-runs-* (upstream #20979 + #20985; merged: 169's rename is folded into 168's 1password text, so the pair is bare-probe idempotent)"
