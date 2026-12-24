#!/usr/bin/env bash
# Unit 154-screensaver-dbus: ScreenSaver D-Bus ownership in the idle service (upstream #20606). (legacy patch 154).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-154}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying ScreenSaver D-Bus ownership in the idle service (unit 154)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# Wave 10 fix (93/149 precedent): push-files lands files/ payloads
# as 644 in git, so the runner's mirror installs this helper
# non-executable; legacy install_new_file installed it 755.
# Restore the bit before the validation below (deployment
# runs it via /usr/bin/python3, but the placed tree must
# stay byte-identical to legacy, mode included).
chmod +x "$FORK_OUT/shell/plugins/services/idle/screensaver.py"
# --- validation ---
grep -q 'screensaverInhibitService' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost the screensaver inhibit service"
grep -q 'applyAppInhibitors' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost applyAppInhibitors"
grep -q 'HEXCIRI_PATH' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost the HEXCIRI_PATH helper command"
grep -q 'function profileSeconds(config, profile, action, fallback)' "$FORK_OUT/shell/plugins/services/idle/IdleModel.js" || die "IdleModel.js lost profileSeconds"
grep -q 'IdleModel.profileSeconds(idleConfig, profile' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost profile-aware timeouts"
grep -q 'firstPartyServiceFor("hexciri.battery")' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost the battery service lookup"
grep -q 'function rescheduleProfile()' "$FORK_OUT/shell/plugins/services/idle/Service.qml" || die "idle Service.qml lost rescheduleProfile"
node --check "$FORK_OUT/shell/plugins/services/idle/IdleModel.js" || die "IdleModel.js fails node --check"
grep -q 'profileSeconds' "$FORK_OUT/shell/plugins/services/idle/IdleModel.js" || die "IdleModel.js lost profileSeconds export"
python3 -m py_compile "$FORK_OUT/shell/plugins/services/idle/screensaver.py" || die "screensaver.py fails py_compile"

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  patch 154: ScreenSaver D-Bus ownership (helper + idle service; tests skipped)"
