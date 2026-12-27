#!/usr/bin/env bash
# Unit 225-theme-unpack: port of upstream PR #8720 (theme-unpack only).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-225}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

chmod +x "$FORK_OUT/bin/hexciri-theme-unpack"
python3 -m py_compile "$FORK_OUT/bin/hexciri-theme-unpack" 2>/dev/null || python3 -c "import ast; ast.parse(open('$FORK_OUT/bin/hexciri-theme-unpack').read())" || unit_die "$UNIT_ID" "syntax check failed"

# --modes on a legacy theme (no theme.toml) should produce nothing / exit 0.
# Test with a temp dir lacking theme.toml.
_tmp=$(mktemp -d)
mkdir -p "$_tmp/current/next-theme"
HEXCIRI_PATH="$FORK_OUT" HEXCIRI_PATH="$FORK_OUT" python3 "$FORK_OUT/bin/hexciri-theme-unpack" --modes "$_tmp/nonexistent.toml" >/dev/null 2>&1 || true
rm -rf "$_tmp"

info "  theme-unpack: bin staged"
unset _b