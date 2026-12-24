#!/usr/bin/env bash
# Unit 208-omarchy-compat-shim: ship bin/omarchy compatibility forwarder.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-208}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

_OMARCHY="$FORK_OUT/bin/omarchy"
[ -f "$_OMARCHY" ] || unit_die "$UNIT_ID" "bin/omarchy not staged"
chmod +x "$_OMARCHY"

# Syntax check.
bash -n "$_OMARCHY" || unit_die "$UNIT_ID" "bash -n failed on bin/omarchy"

# Executable bit.
[ -x "$_OMARCHY" ] || unit_die "$UNIT_ID" "bin/omarchy not executable"

# Forwarder sanity: rewrite + unknown command. Run against the staged hexciri
# binary if present (best-effort; skip if missing).
if [ -x "$FORK_OUT/bin/hexciri" ]; then
  out="$("$_OMARCHY" frobnicate 2>&1)" || true
  echo "$out" | grep -qi "unknown" || unit_die "$UNIT_ID" "omarchy shim did not report unknown command clearly"
  # rewrite check: omarchy -> hexciri in a theme name (dry-ish: just echo via hexciri? skip exec)
fi

# No omarchy-named path leaks in the shim beyond its own name.
if grep -n '/usr/share/omarchy\|/var/lib/omarchy\|/run/omarchy' "$_OMARCHY" | grep -q .; then
  unit_die "$UNIT_ID" "omarchy path leaked into bin/omarchy"
fi

info "  omarchy-compat-shim: bin/omarchy forwarder staged"
unset _OMARCHY