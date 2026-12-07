#!/usr/bin/env bash
# Unit 44-gruvbox-keyboard-amber: gruvbox keyboard backlight warm amber #d8a657 (PR #20031). (legacy patch 44).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-44}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
# End-of-patch check: exact bytes, '#d8a657' plus one trailing newline.
if [ -f "$FORK_OUT/themes/gruvbox/keyboard.rgb" ]; then
  [ "$(cat "$FORK_OUT/themes/gruvbox/keyboard.rgb")" = "#d8a657" ] || die "gruvbox keyboard.rgb content is not #d8a657"
  [ "$(wc -c <"$FORK_OUT/themes/gruvbox/keyboard.rgb" | tr -d ' ')" = "8" ] || die "gruvbox keyboard.rgb is not '#d8a657' plus newline"
fi
info "  gruvbox-keyboard-amber: gruvbox keyboard backlight is warm amber #d8a657 (PR #20031)"
