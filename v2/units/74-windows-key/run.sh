#!/usr/bin/env bash
# Unit 74-windows-key: Windows product key from firmware (MSDM + OA3 + SMBIOS + ACPI sweep, Setup menu row). (legacy patch 74).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-74}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
# --- 0. Guard: install.sh must allowlist the bare name windows-key ---
# The bin only ships if is_allowed_bin() admits it; without the entry the
# copy loop silently skips upstream omarchy-windows-key and the menu row
# below would call a missing command. Scoped to the function body so a
# stray comment mention cannot fake a pass (patch 52/56 pattern, stricter).
_INSTALL_SH="$HEXCIRI_REPO_ROOT/v2/install.sh"
[ -f "$_INSTALL_SH" ] || die "v2/install.sh not found under HEXCIRI_REPO_ROOT ($HEXCIRI_REPO_ROOT), cannot verify the bin allowlist"
_ALLOW_BODY="$(awk '/^is_allowed_bin\(\)/,/^}/' "$_INSTALL_SH")"
[ -n "$_ALLOW_BODY" ] || die "is_allowed_bin() not found in v2/install.sh, cannot verify the bin allowlist"
case "$_ALLOW_BODY" in
  *'windows-key'*) ;;
  *) die "v2/install.sh does not list windows-key in the bin allowlist (is_allowed_bin), add the bare name before this patch can apply (upstream bin/omarchy-windows-key would otherwise never ship)" ;;
esac
# A glob in the case list would read `windows-* |` (or `windows-*)` as
# the last entry); the explanatory comment below the list says
# "windows-* glob" with no such suffix, so it cannot fake a hit.
if printf '%s' "$_ALLOW_BODY" | grep -qE 'windows-\*( \||\))'; then  die "v2/install.sh lists a windows-* glob in the bin allowlist, which would also admit windows-vm (Docker/KVM VM manager, explicitly out); the entry must be the bare name windows-key only"
fi

# --- 1. The shipped bin must be the renamed upstream one ---
# Patches run after copy_subsets + rename_files + rewrite_contents, so
# FORK_OUT/bin/hexciri-windows-key must already exist here with the
# rename applied. A missing bin, or one that still carries upstream
# names, dies loudly -- never a menu row pointing at nothing.
_BIN="$FORK_OUT/bin/hexciri-windows-key"
[ -f "$_BIN" ] || die "FORK_OUT/bin/hexciri-windows-key is missing: the bin copy loop did not ship it (is_allowed_bin guard passed but the upstream file is gone at this pin?)"
[ -x "$_BIN" ] || die "FORK_OUT/bin/hexciri-windows-key is not executable"
grep -qF 'HEXCIRI_MSDM_PATH' "$_BIN" || die "hexciri-windows-key does not read HEXCIRI_MSDM_PATH: the OMARCHY_ -> HEXCIRI_ rename did not land (upstream var name changed at this pin?)"
grep -qF 'OMARCHY_MSDM_PATH' "$_BIN" && die "hexciri-windows-key still reads OMARCHY_MSDM_PATH: the rename did not apply"
grep -qF 'hexciri-cmd-present' "$_BIN" || die "hexciri-windows-key does not call hexciri-cmd-present: the omarchy- rename did not land"
grep -qF 'omarchy-cmd-present' "$_BIN" && die "hexciri-windows-key still calls omarchy-cmd-present: the rename did not apply"
grep -qF "[A-Z0-9]{5}(-[A-Z0-9]{5}){4}" "$_BIN" || die "hexciri-windows-key lost the upstream key regex"
# The two not-found messages exist only in the MSDM-only bin; the swept bin
# (this patch's own output, or a re-run after the fold) carries the single
# combined message instead. Accept either shape.
if grep -qF 'sweep_acpi_tables' "$_BIN"; then
  grep -qF 'No Windows license key found in firmware (checked MSDM/OA3/SMBIOS + all ACPI tables).' "$_BIN" || die "hexciri-windows-key lost the swept not-found message"
else
  grep -qF 'No Windows license key found in firmware.' "$_BIN" || die "hexciri-windows-key lost the upstream table-absent message"
  grep -qF 'Firmware license table found, but no Windows product key could be extracted.' "$_BIN" || die "hexciri-windows-key lost the upstream no-key message"
fi
grep -qF '/sys/firmware/acpi/tables/MSDM' "$_BIN" || die "hexciri-windows-key lost the upstream MSDM default path"

# --- 1b. Wider sweep (folded from patch 75): replace the MSDM-only body ---
# with the v1 shell's wider sweep (MSDM + OA3 + SMBIOS + all ACPI tables).
# Runs here, right after the section-1 guards verified the MSDM-only bin,
# so the MSDM-only body never survives to the installed tree.
if grep -qF 'sweep_acpi_tables' "$_BIN"; then
  info "windows-key wider sweep already present, skipping bin edit"
else
  grep -qF 'if [[ ! -e $MSDM ]]; then' "$_BIN" || die "hexciri-windows-key has no MSDM-only early exit and no sweep: not the patch-74 bin (upstream text changed?)"
  grep -qF 'read_msdm() {' "$_BIN" || die "hexciri-windows-key has no read_msdm helper: not the patch-74 bin"

# --- 1. Replace the MSDM-only body with the wider sweep ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern). The splice keeps the shebang, the omarchy:
# metadata lines, `set -euo pipefail`, and the MSDM assignment, and
# replaces everything after the MSDM line with the v1 sweep body.
step "Widening hexciri-windows-key sweep (MSDM + OA3 + SMBIOS + ACPI tables)"
_PY_OUT="$(mktemp)"
python3 "$UNIT_DIR/edits/block00.py" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 75 bin edit failed"; }
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"
fi

# --- 2. The spliced bin must still parse ---
bash -n "$_BIN" || die "hexciri-windows-key fails bash -n after the splice"

printf 'windows-key sweep patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 75: hexciri-windows-key widened to MSDM + OA3 + SMBIOS + all-ACPI-tables sweep (v1 hexciri-hw port)"

# --- 2. Menu row: Setup > Windows product key, last setup.* row ---
# The python block prints one "patched: ..." line (or an "already present,
# skipping" line); output goes through a temp file, not straight to
# $_patch_log, so a trailing info line cannot clobber it (patch 50's
# pattern). Icon U+F0372 from the codepoint (patch 78).
step "Adding Setup > Windows product key menu row"
_PY_OUT="$(mktemp)"
python3 "$UNIT_DIR/edits/block01.py" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 74 menu edit failed"; }
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'windows-key patch: %d menu row blocks applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 74: Setup > Windows product key row added with U+F0372 icon (bin hexciri-windows-key, MSDM + OA3 + SMBIOS + ACPI sweep; patches 75/76/78 folded in)"
