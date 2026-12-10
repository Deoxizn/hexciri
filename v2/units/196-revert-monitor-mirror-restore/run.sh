#!/usr/bin/env bash
# Unit 196-revert-monitor-mirror-restore: revert unit 195 (upstream PR
# #21937). The config.reloaded recheck it added broke mouse movement
# between monitors on Devi's desktop right after updating to 885b75d, so
# the hook block and the header-comment rewording are removed entirely,
# restoring monitor-settings.lua to its exact pre-195 fork text.
#
# The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-196}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Reverting saved monitor settings recheck after leaving Mirror (unit 196)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Validate the reverted file: the recheck hook is gone, the original comment
# is back, and the Lua is brace/paren balanced. No qmllint or quickshell in
# this environment; this revert is Lua-only.
python3 - "$FORK_OUT" <<'PYEOF' || die "unit 196 validation failed"
import sys

out = sys.argv[1]
with open(out + "/default/hypr/monitor-settings.lua", encoding="utf-8") as f:
    lua = f.read()
assert 'hl.on("config.reloaded"' not in lua, "monitor-settings.lua: config.reloaded hook still present"
assert "During config load an output leaving Mirror still reports itself as mirrored." not in lua, "monitor-settings.lua: unit 195 comment still present"
assert "Recheck after a reload or a monitor arrival, skipping monitors already" not in lua, "monitor-settings.lua: unit 195 header comment still present"
for anchor in ("Applied again when a monitor arrives, skipping one that already runs as",
               "saved, so plugging it back in doesn't reconfigure it for nothing.",
               'M.apply(true)\n\n'
               'hl.on("hyprland.start", function()'):
    assert anchor in lua, "monitor-settings.lua: missing pre-195 anchor %r" % anchor
assert lua.count("M.apply(true)") == 1, "monitor-settings.lua: M.apply(true) must appear exactly once"
assert lua.count("{") == lua.count("}"), "monitor-settings.lua: brace imbalance"
assert lua.count("(") == lua.count(")"), "monitor-settings.lua: paren imbalance"
print("monitor-settings.lua: config.reloaded recheck removed, pre-195 text restored, Lua balanced")
PYEOF
info "  monitor settings: config.reloaded recheck reverted (unit 195 regression)"
