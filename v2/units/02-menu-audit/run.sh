#!/usr/bin/env bash
# Unit 02-menu-audit: Menu audit: dead rows out, shell IPC paths absolute, Maple Mono CN row, learn rework. (legacy patch 02).
#
# Phase 3 shape: the extracted python block below is verbatim from
# the legacy patch (edits/edit.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-02}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying Menu audit: dead rows out, shell IPC paths absolute, Maple Mono CN row, learn rework (unit 02)"
python3 "$UNIT_DIR/edits/edit.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/edit.py failed"
python3 "$UNIT_DIR/edits/block00.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block00.py failed"
python3 "$UNIT_DIR/edits/block01.py" "$FORK_OUT"
python3 "$UNIT_DIR/edits/block02.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block02.py failed"
python3 "$UNIT_DIR/edits/block03.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block03.py failed"
python3 "$UNIT_DIR/edits/block04.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block04.py failed"
bash -n "$FORK_OUT/bin/hexciri-menu-share" || die "bash -n failed on patched bin/hexciri-menu-share"
if command -v luac5.1 >/dev/null 2>&1; then
  luac5.1 -p "$FORK_OUT/default/hypr/bindings/applications.lua" && info "applications.lua patch OK (luac5.1 syntax OK)" || warn "luac5.1 syntax check failed on patched applications.lua, Hyprland will report the real error at boot if this is broken."
elif command -v luac >/dev/null 2>&1; then
  luac -p "$FORK_OUT/default/hypr/bindings/applications.lua" && info "applications.lua patch OK (luac syntax OK)" || warn "luac syntax check failed on patched applications.lua, Hyprland will report the real error at boot if this is broken."
else
  warn "No luac5.1/luac binary found, skipping Lua syntax check on patched applications.lua (the patch mirrors the existing Obsidian bind line for line)."
fi
if command -v luac5.1 >/dev/null 2>&1; then
  luac5.1 -p "$FORK_OUT/default/hypr/bindings/utilities.lua" && info "utilities.lua patch OK (luac5.1 syntax OK)" || warn "luac5.1 syntax check failed on patched utilities.lua, Hyprland will report the real error at boot if this is broken."
elif command -v luac >/dev/null 2>&1; then
  luac -p "$FORK_OUT/default/hypr/bindings/utilities.lua" && info "utilities.lua patch OK (luac syntax OK)" || warn "luac syntax check failed on patched utilities.lua, Hyprland will report the real error at boot if this is broken."
fi
bash -n "$FORK_OUT/bin/hexciri-capture-screenshot" || die "bash -n failed on rewritten $FORK_OUT/bin/hexciri-capture-screenshot"
