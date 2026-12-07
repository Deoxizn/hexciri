#!/usr/bin/env bash
# Unit 84-theme-bg-generate: Draw a theme background from its colors when a theme has none (upstream PR #20097 slice). (legacy patch 84).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-84}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Draw a theme background from its colors when a theme has none (unit 84)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
bash -n "$FORK_OUT/bin/hexciri-theme-bg-generate" || die "bin/hexciri-theme-bg-generate fails bash -n"
bash -n "$FORK_OUT/bin/hexciri-theme-set" || die "bin/hexciri-theme-set fails bash -n after the fallback edit"
grep -q 'hexciri-theme-bg-generate "$NEXT_THEME_PATH" || true' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the bg-generate fallback call"
grep -q "backgrounds/hexciri.png" "$FORK_OUT/bin/hexciri-theme-bg-generate" || die "bg-generate lost its hexciri.png output path"
grep -q 'JetBrainsMono Nerd Font' "$FORK_OUT/bin/hexciri-theme-bg-generate" || die "bg-generate lost its fork icon font"
# The mark is a literal U+F303 glyph in the source (upstream's style), not
# a $'\uF303' escape: this bash leaves \uF303 unexpanded (C locale), which
# the behavior sim caught -- the escape would have reached magick as the
# six literal characters \uF303. $'\xef\x8c\x83' is the same three bytes.
grep -q $'\xef\x8c\x83' "$FORK_OUT/bin/hexciri-theme-bg-generate" || die "bg-generate lost its literal U+F303 mark glyph"
if grep -q 'omarchy-theme-bg-generate\|backgrounds/omarchy.png\|-font omarchy' "$FORK_OUT/bin/hexciri-theme-bg-generate" "$FORK_OUT/bin/hexciri-theme-set"; then
  die "upstream 'omarchy' reference survived in the bg-generate files"
fi
# files/bin/* payloads land 644 in a fresh clone (push-files
# drops the exec bit); the runner mirrors the mode, so chmod
# the bin before the legacy -x check (Wave 5's 93 precedent).
chmod +x "$FORK_OUT/bin/hexciri-theme-bg-generate"
[ -x "$FORK_OUT/bin/hexciri-theme-bg-generate" ] || die "bin/hexciri-theme-bg-generate is not executable"


# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  patch 84: theme-bg-generate + theme-set fallback (PR #20097 slice; packaged-backgrounds machinery skipped)"
