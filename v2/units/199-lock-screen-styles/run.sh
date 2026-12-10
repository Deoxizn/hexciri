#!/usr/bin/env bash
# Unit 199-lock-screen-styles: optional clock and status styles on the
# lock screen (upstream PR #22192). lock.style in shell.json: "plain"
# (default, or unset) is the field alone; "clock" puts a large time and
# date above the field with network and battery in the corner; "line"
# puts one line under the field; "corner" puts network and battery in
# the corner with no clock. LockStatus.qml lands verbatim from the PR
# head via files/; block00.py edits LockView.qml (style props, status
# Loader, fingerprintNotice id), Service.qml (style/clockResyncs
# passthrough to both views, lockStyle prop, lock resync IPC), and the
# clock-resync service unit 96 placed (lock ExecStart line). The
# Settings dropdown (lock.style Plain/Clock/Line/Corner) lands
# separately in Deoxizn/hexciri-settings; this unit is the shell half.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-199}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Adding optional clock and status styles to the lock screen (unit 199)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Validate the delivered file and the edited files. QML is
# brace-balance checked only: no qmllint or quickshell in this env.
python3 - "$FORK_OUT" <<'PYEOF' || die "unit 199 validation failed"
import sys

out = sys.argv[1]

with open(out + "/shell/plugins/lock/LockStatus.qml", encoding="utf-8") as f:
    status = f.read()
assert status.count("\n") == 189, "LockStatus.qml: want 189 lines, got %d" % status.count("\n")
assert "omarchy" not in status.lower(), "LockStatus.qml: leftover omarchy ref"
assert "property string style" in status, "LockStatus.qml: style prop missing"
assert 'objectName: "lockStatusCorner"' in status, "LockStatus.qml: corner readout missing"
assert 'objectName: "lockStatusClock"' in status, "LockStatus.qml: clock readout missing"
assert 'objectName: "lockStatusLine"' in status, "LockStatus.qml: line readout missing"
assert "Clock.WallClock" in status, "LockStatus.qml: WallClock missing"
assert "onClockResyncsChanged: clock.resync()" in status, "LockStatus.qml: clock resync hook missing"
for name in ("LockStatus.qml",):
    assert status.count("{") == status.count("}"), "%s: brace imbalance" % name
    assert status.count("(") == status.count(")"), "%s: paren imbalance" % name
    assert status.count("[") == status.count("]"), "%s: bracket imbalance" % name

# The components LockStatus.qml imports must exist in the fork.
for rel in ("shell/plugins/panels/clock/WallClock.qml",
            "shell/plugins/panels/network/Model.js",
            "shell/plugins/panels/power/Model.js"):
    with open(out + "/" + rel, encoding="utf-8") as f:
        dep = f.read()
    assert dep, "%s: empty" % rel
with open(out + "/shell/plugins/panels/clock/WallClock.qml", encoding="utf-8") as f:
    assert "function resync()" in f.read(), "WallClock.qml: resync() missing (unit 96)"
with open(out + "/shell/plugins/panels/power/Model.js", encoding="utf-8") as f:
    power = f.read()
assert "function batteryIcon" in power, "PowerModel: batteryIcon missing"
assert "function batteryFraction" in power, "PowerModel: batteryFraction missing"
with open(out + "/shell/plugins/panels/network/Model.js", encoding="utf-8") as f:
    net = f.read()
assert "function connectionIcon" in net, "NetworkModel: connectionIcon missing"
assert "function connectivityState" in net, "NetworkModel: connectivityState missing"
assert "function connectedSignalStrength" in net, "NetworkModel: connectedSignalStrength missing"

with open(out + "/shell/plugins/lock/LockView.qml", encoding="utf-8") as f:
    view = f.read()
assert 'property string style: "plain"' in view, "LockView.qml: style prop missing"
assert "property int clockResyncs: 0" in view, "LockView.qml: clockResyncs prop missing"
assert 'readonly property bool statusShown: ["clock", "line", "corner"].indexOf(style) !== -1' in view, "LockView.qml: statusShown missing"
assert 'objectName: "lockStatusLoader"' in view, "LockView.qml: status Loader missing"
assert "active: root.statusShown && root.loadBackground" in view, "LockView.qml: Loader gate missing"
assert "sourceComponent: LockStatus {" in view, "LockView.qml: LockStatus source missing"
assert "id: fingerprintNotice" in view, "LockView.qml: fingerprintNotice id missing"
assert view.count("{") == view.count("}"), "LockView.qml: brace imbalance"
assert view.count("(") == view.count(")"), "LockView.qml: paren imbalance"
assert view.count("[") == view.count("]"), "LockView.qml: bracket imbalance"

with open(out + "/shell/plugins/lock/Service.qml", encoding="utf-8") as f:
    svc = f.read()
assert "readonly property string lockStyle: {" in svc, "Service.qml: lockStyle prop missing"
assert 'return config && typeof config.style === "string" ? config.style : "plain"' in svc, "Service.qml: lockStyle fallback missing"
assert svc.count("property int clockResyncs: 0") == 1, "Service.qml: clockResyncs prop count wrong"
assert svc.count("style: root.lockStyle") == 2, "Service.qml: want style passed to both LockViews"
assert svc.count("clockResyncs: root.clockResyncs") == 2, "Service.qml: want clockResyncs passed to both LockViews"
assert "function resync(): string {" in svc, "Service.qml: lock resync IPC missing"
assert "root.clockResyncs++" in svc, "Service.qml: resync counter missing"
assert svc.count("{") == svc.count("}"), "Service.qml: brace imbalance"
assert svc.count("(") == svc.count(")"), "Service.qml: paren imbalance"
assert svc.count("[") == svc.count("]"), "Service.qml: bracket imbalance"

with open(out + "/etc/systemd/user/hexciri-clock-resync.service", encoding="utf-8") as f:
    unit = f.read()
assert "Description=Restart the bar and lock clocks after the system clock jumped" in unit, "clock-resync: description missing"
assert "ExecStart=/usr/share/hexciri/bin/hexciri-shell -q lock resync" in unit, "clock-resync: lock ExecStart missing"
assert "ExecStart=/usr/share/hexciri/bin/hexciri-shell -q hexciri.clock resync" in unit, "clock-resync: bar ExecStart lost"
assert "ExecStart=/usr/share/hexciri/bin/hexciri-shell -q pizza.dirty.clock resync" in unit, "clock-resync: clock ExecStart lost"

print("LockStatus.qml: 189 lines, verbatim PR file, deps present")
print("LockView.qml: style props, status Loader, fingerprintNotice id")
print("Service.qml: lockStyle, clockResyncs, both views, resync IPC")
print("clock-resync: lock ExecStart present, bar/clock lines kept")
PYEOF
info "  lock screen styles: plain/clock/line/corner via lock.style"
