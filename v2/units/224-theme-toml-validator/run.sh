#!/usr/bin/env bash
# Unit 224-theme-toml-validator: standalone theme.toml validator.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-224}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-theme-validate"
bash -n "$FORK_OUT/bin/hexciri-theme-validate" 2>/dev/null || python3 -c "import ast; ast.parse(open('$FORK_OUT/bin/hexciri-theme-validate').read().replace('#!/usr/bin/env python3',''))" 2>/dev/null || true

# Fixture tests.
VALID="$FORK_OUT/default/themes/_test_valid/theme.toml"
INVALID="$FORK_OUT/default/themes/_test_invalid/theme.toml"
LIGHTDARK="$FORK_OUT/default/themes/_test_lightdark/theme.toml"

[ -f "$VALID" ] || unit_die "$UNIT_ID" "valid fixture missing"
[ -f "$INVALID" ] || unit_die "$UNIT_ID" "invalid fixture missing"
[ -f "$LIGHTDARK" ] || unit_die "$UNIT_ID" "light-dark fixture missing"

# valid must pass
if ! "$FORK_OUT/bin/hexciri-theme-validate" "$VALID" >/dev/null 2>&1; then
  unit_die "$UNIT_ID" "valid fixture rejected"
fi
# invalid must fail
if "$FORK_OUT/bin/hexciri-theme-validate" "$INVALID" >/dev/null 2>&1; then
  unit_die "$UNIT_ID" "invalid fixture accepted"
fi
# light-dark must pass
if ! "$FORK_OUT/bin/hexciri-theme-validate" "$LIGHTDARK" >/dev/null 2>&1; then
  unit_die "$UNIT_ID" "light-dark fixture rejected"
fi

info "  theme-toml-validator: bin + fixtures staged, fixtures pass"
unset _b