#!/usr/bin/env bash
# Unit 07-31-theme-set-gnome: theme-set-gnome writes GTK settings + theme-helper reduction (legacy patches 07 + 31).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-07}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying theme-set-gnome + theme-helper reduction (unit 07-31)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on edited install.sh"
# Every edited file must still parse. Missing files were warned and
# skipped above, so only check the ones that exist.
for _f in hexciri-theme-color hexciri-theme-set-glass hexciri-theme-set-gnome hexciri-theme-set-qt; do
  if [ -f "$FORK_OUT/bin/$_f" ]; then
    bash -n "$FORK_OUT/bin/$_f" || die "bash -n failed on patched $_f"
  fi
done
unset _f
_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-icons-test.sh"
[ -f "$_TEST" ] || unit_die "$UNIT_ID" "theme icons test missing: $_TEST"
bash "$_TEST" "$FORK_OUT" || unit_die "$UNIT_ID" "theme icons test failed"
unset _TEST
info "  theme-set-gnome + theme-helper-reduction: gnome writes GTK settings.ini + dconf (theme icons.theme / Yaru-blue / Adwaita, prefer-dark) with one dconf dump, gsettings only on change; theme-color is awk-free, glass scans once (#20131); qt follows the resolved icon theme; installer adds the AUR Yaru icon theme best-effort"
