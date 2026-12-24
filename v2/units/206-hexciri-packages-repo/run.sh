#!/usr/bin/env bash
# Unit 206-hexciri-packages-repo: add the optional [hexciri] package repository
# to /etc/pacman.conf (SigLevel Optional) for hyprsm and hyprcalc.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-206}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Adding [hexciri] package repository to pacman.conf (unit 206)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  rm -f "$_PY_OUT"
done
unset _b
bash -n "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "bash -n failed on edited install.sh"
grep -qF 'step "Adding Hexciri package repository to pacman.conf"' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the packages repo step"
grep -qF '[hexciri]' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the [hexciri] repo section"
grep -qF 'SigLevel = Optional' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost SigLevel = Optional"
grep -qF 'Server = https://github.com/Deoxizn/hexciri/releases/download/packages' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the packages release server URL"
info "  patch 206: [hexciri] package repository added to pacman.conf (SigLevel Optional)"
