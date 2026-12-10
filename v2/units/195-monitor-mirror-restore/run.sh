#!/usr/bin/env bash
# Unit 195-monitor-mirror-restore: restore saved monitor settings after
# leaving Mirror (upstream PR #21937). An external display still reports
# itself as a mirror while Hyprland reads the config that switches it to
# Extend, so the saved-settings pass skips it and one reload leaves it at
# its default position and scale. The fix rechecks the saved settings on
# config.reloaded; the second pass leaves active mirrors and displays
# already running as saved alone.
#
# The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-195}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Restoring saved monitor settings after leaving Mirror (unit 195)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Validate the edited file: the recheck hook is present, the comment
# matches upstream, and the Lua is brace/paren balanced. No qmllint or
# quickshell in this environment; this port is Lua-only.
python3 - "$FORK_OUT" <<'PYEOF' || die "unit 195 validation failed"
import sys

out = sys.argv[1]
with open(out + "/default/hypr/monitor-settings.lua", encoding="utf-8") as f:
    lua = f.read()
for anchor in ('hl.on("config.reloaded", function()',
               "M.apply(false)",
               "Recheck after a reload or a monitor arrival, skipping monitors already",
               "During config load an output leaving Mirror still reports itself as mirrored."):
    assert anchor in lua, "monitor-settings.lua: missing anchor %r" % anchor
assert lua.count('hl.on("config.reloaded"') == 1, "monitor-settings.lua: config.reloaded hook must appear exactly once"
assert lua.count("M.apply(true)") == 1, "monitor-settings.lua: M.apply(true) must appear exactly once"
assert lua.count("{") == lua.count("}"), "monitor-settings.lua: brace imbalance"
assert lua.count("(") == lua.count(")"), "monitor-settings.lua: paren imbalance"
print("monitor-settings.lua: config.reloaded recheck present, Lua balanced")
PYEOF
info "  monitor settings: saved layout restored after leaving Mirror"
