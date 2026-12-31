#!/usr/bin/env bash
# Unit 199-lock-screen-styles: optional clock and status styles on the
# lock screen (upstream PR #22192) plus the lock layout/blur/splash/theme
# widgets work (#24989 #25590 #25613). lock.style in shell.json: "plain"
# (default, or unset) is the field alone; "clock" puts a large time and
# date above the field with network and battery in the corner; "line"
# puts one line under the field; "corner" puts network and battery in
# the corner with no clock. lock.layout picks modern field/clock/corner/
# splash/theme arrangements; legacy lock.style still drives the view when
# no modern layout is selected. LockStatus.qml and Mark.qml land from
# files/; block11.py edits LockView.qml, Service.qml, shell.qml,
# PluginShellApi.qml, Commons/qmldir, clock Model.js and bin/hexciri,
# removes the old panels/clock/WallClock.qml in favour of
# Commons/WallClock.qml, and adds bin/hexciri-lock-screen.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-199}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Adding optional clock, layout and theme widgets to the lock screen (unit 199)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# Validate the delivered files and the edited files. QML is brace-balance
# checked only: no qmllint or quickshell in this env.
python3 - "$FORK_OUT" <<'PYEOF' || die "unit 199 validation failed"
import sys

out = sys.argv[1]

with open(out + "/shell/plugins/lock/LockStatus.qml", encoding="utf-8") as f:
    status = f.read()
assert status.count("\n") == 188, "LockStatus.qml: want 188 lines, got %d" % status.count("\n")
assert "omarchy" not in status.lower(), "LockStatus.qml: leftover omarchy ref"
assert "property string style" in status, "LockStatus.qml: style prop missing"
assert 'objectName: "lockStatusCorner"' in status, "LockStatus.qml: corner readout missing"
assert 'objectName: "lockStatusClock"' in status, "LockStatus.qml: clock readout missing"
assert 'objectName: "lockStatusLine"' in status, "LockStatus.qml: line readout missing"
assert "Commons.WallClock" in status, "LockStatus.qml: Commons WallClock missing"
assert "Clock.WallClock" not in status, "LockStatus.qml: sibling Clock.WallClock should be gone"
assert "onClockResyncsChanged: clock.resync()" in status, "LockStatus.qml: clock resync hook missing"
for name in ("LockStatus.qml",):
    assert status.count("{") == status.count("}"), "%s: brace imbalance" % name
    assert status.count("(") == status.count(")"), "%s: paren imbalance" % name
    assert status.count("[") == status.count("]"), "%s: bracket imbalance" % name

# The components LockStatus.qml imports must exist in the fork.
for rel in ("shell/Commons/WallClock.qml",
            "shell/plugins/panels/network/Model.js",
            "shell/plugins/panels/power/Model.js"):
    with open(out + "/" + rel, encoding="utf-8") as f:
        dep = f.read()
    assert dep, "%s: empty" % rel
with open(out + "/shell/Commons/WallClock.qml", encoding="utf-8") as f:
    wall = f.read()
assert "function resync()" in wall, "Commons/WallClock.qml: resync() missing"
assert "interval = step - Date.now() % step" in wall, "Commons/WallClock.qml: inline tick interval missing"
assert "Model.msUntilNextTick" not in wall, "Commons/WallClock.qml: still depends on clock Model"
assert not __import__("os").path.exists(out + "/shell/plugins/panels/clock/WallClock.qml"), \
    "old panels/clock/WallClock.qml should be removed"
with open(out + "/shell/plugins/panels/clock/Model.js", encoding="utf-8") as f:
    clock_model = f.read()
assert "function msUntilNextTick" not in clock_model, "clock Model.js: msUntilNextTick should be removed"
assert "msUntilNextTick" not in clock_model, "clock Model.js: msUntilNextTick export should be removed"
assert "function monthGrid" in clock_model, "clock Model.js: calendar code lost"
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
assert "readonly property bool legacyLayout: layout === \"\" || layout === \"field\"" in view, "LockView.qml: legacyLayout missing"
assert 'readonly property bool statusShown: root.legacyLayout && ["clock", "line", "corner"].indexOf(style) !== -1' in view, "LockView.qml: statusShown missing/legacy gate absent"
assert 'property var config: ({})' in view, "LockView.qml: config prop missing"
assert "property var shades: null" in view, "LockView.qml: shades prop missing"
assert 'readonly property bool splash: layout === "splash"' in view, "LockView.qml: splash property missing"
assert 'readonly property bool cornerClock: layout === "corner"' in view, "LockView.qml: cornerClock missing"
assert 'readonly property bool themed: layout === "theme"' in view, "LockView.qml: themed missing"
assert 'objectName: "lockStatusLoader"' in view, "LockView.qml: status Loader missing"
assert "active: root.statusShown && root.loadBackground" in view, "LockView.qml: Loader gate missing"
assert "sourceComponent: LockStatus {" in view, "LockView.qml: LockStatus source missing"
assert "id: fingerprintNotice" in view, "LockView.qml: fingerprintNotice id missing"
assert 'objectName: "lockMark"' in view, "LockView.qml: lockMark loader missing"
assert 'HEXCIRI_PATH' in view and '/default/splash/ui/Mark.qml' in view, "LockView.qml: Mark.qml path missing"
assert 'objectName: "lockClock"' in view, "LockView.qml: lockClock missing"
assert "PlacedWidgets {" in view, "LockView.qml: PlacedWidgets missing"
assert "shades: root.shades" in view, "LockView.qml: shades passed to widgets missing"
assert "blurEnabled: root.loadBackground && wallpaper.ready && root.config.blur !== false" in view, "LockView.qml: lock.blur gate missing"
assert 'objectName: "lockField"' in view, "LockView.qml: lockField objectName missing"
assert "Util.placed(root.themed ? root.config : {}, width, height, parent)" in view, "LockView.qml: field placement missing"
assert "Util.alpha(Commons.Color.lock.background, 1)" in view, "LockView.qml: themed solid field missing"
assert "property string keyboardLayout" in view and "keyboardLayoutIndicator" in view, "LockView.qml: fork keyboard layout label lost"
assert "speaks" in view and "Accessible.announce" in view, "LockView.qml: fork speech accessibility lost"
assert view.count("{") == view.count("}"), "LockView.qml: brace imbalance"
assert view.count("(") == view.count(")"), "LockView.qml: paren imbalance"
assert view.count("[") == view.count("]"), "LockView.qml: bracket imbalance"

with open(out + "/shell/plugins/lock/Service.qml", encoding="utf-8") as f:
    svc = f.read()
assert "readonly property string lockStyle: {" in svc, "Service.qml: lockStyle prop missing"
assert 'return config && typeof config.style === "string" ? config.style : "plain"' in svc, "Service.qml: lockStyle fallback missing"
assert 'import "ClockFormat.js" as ClockFormat' in svc, "Service.qml: ClockFormat import missing"
assert "readonly property var lockConfig:" in svc, "Service.qml: lockConfig missing"
assert "readonly property string timeFormat: ClockFormat.timeFormat(shell && shell.barConfig)" in svc, "Service.qml: timeFormat missing"
assert "readonly property var backgroundService:" in svc, "Service.qml: backgroundService missing"
assert svc.count("property int clockResyncs: 0") == 1, "Service.qml: clockResyncs prop count wrong"
assert svc.count("style: root.lockStyle") == 2, "Service.qml: want style passed to both LockViews"
assert svc.count("clockResyncs: root.clockResyncs") == 2, "Service.qml: want clockResyncs passed to both LockViews"
assert svc.count("config: root.lockConfig") == 2, "Service.qml: want config passed to both LockViews"
assert svc.count("now: root.now") == 2, "Service.qml: want now passed to both LockViews"
assert svc.count("timeFormat: root.timeFormat") == 2, "Service.qml: want timeFormat passed to both LockViews"
assert svc.count("shades: root.backgroundService?.shades ?? null") == 2, "Service.qml: want shades passed to both LockViews"
assert "LazyLoader {" in svc and "component: WallClock {}" in svc, "Service.qml: common lock clock loader missing"
assert '["clock", "corner", "theme"].includes(root.lockConfig.layout)' in svc, "Service.qml: clock loader active layouts missing"
assert "function resync(): string {" in svc, "Service.qml: lock resync IPC missing"
assert "root.clockResyncs++" in svc, "Service.qml: resync counter missing"
assert "if (clockLoader.item) clockLoader.item.resync()" in svc, "Service.qml: lock layout clock resync missing"
assert "takeWakeKey" in svc and "keyboardLayout" in svc and "multipleKeyboardLayouts" in svc, "Service.qml: fork lock features lost"
assert svc.count("{") == svc.count("}"), "Service.qml: brace imbalance"
assert svc.count("(") == svc.count(")"), "Service.qml: paren imbalance"
assert svc.count("[") == svc.count("]"), "Service.qml: bracket imbalance"

with open(out + "/etc/systemd/user/hexciri-clock-resync.service", encoding="utf-8") as f:
    unit = f.read()
assert "Description=Restart the bar and lock clocks after the system clock jumped" in unit, "clock-resync: description missing"
assert "ExecStart=/usr/share/hexciri/bin/hexciri-shell -q lock resync" in unit, "clock-resync: lock ExecStart missing"
assert "ExecStart=/usr/share/hexciri/bin/hexciri-shell -q hexciri.clock resync" in unit, "clock-resync: bar ExecStart lost"
assert "ExecStart=/usr/share/hexciri/bin/hexciri-shell -q pizza.dirty.clock resync" in unit, "clock-resync: clock ExecStart lost"

with open(out + "/shell/plugins/lock/ClockFormat.js", encoding="utf-8") as f:
    fmt = f.read()
assert "hexciri.clock" in fmt and "omarchy.clock" not in fmt, "ClockFormat.js: fork clock id not used"
assert "verticalFormat" in fmt and "module.exports" in fmt, "ClockFormat.js: format/export missing"

with open(out + "/shell/Commons/qmldir", encoding="utf-8") as f:
    qmldir = f.read()
assert "WallClock 1.0 WallClock.qml" in qmldir, "Commons/qmldir: WallClock missing"

with open(out + "/shell/services/PluginShellApi.qml", encoding="utf-8") as f:
    api = f.read()
assert "property var lockConfig: ({})" in api, "PluginShellApi.qml: lockConfig missing"

with open(out + "/shell/shell.qml", encoding="utf-8") as f:
    shell = f.read()
assert "function publicLockConfigFor(manifest)" in shell, "shell.qml: publicLockConfigFor missing"
assert shell.count("lockConfig: shell.publicLockConfigFor(manifest)") == 1, "shell.qml: lockConfig create missing"
assert shell.count("shellApi.lockConfig = shell.publicLockConfigFor(shellManifest)") == 1, "shell.qml: lockConfig sync missing"
assert "menuConfig" in shell and "idleConfig" in shell, "shell.qml: existing clone config lost"

with open(out + "/bin/hexciri", encoding="utf-8") as f:
    cli = f.read()
assert 'GROUP_DESCRIPTIONS[lock]="Lock screen appearance"' in cli, "bin/hexciri: lock group description missing"

with open(out + "/bin/hexciri-shell-config", encoding="utf-8") as f:
    cfg = f.read()
for needle in ('THEME_LAYOUT="$HOME/.local/state/hexciri/current/theme/unpacked/shell.json"',
               "themed_config()", "shown_config()", "hexciri-shell shell listShellConfig",
               "drop_theme_edits()", "commit_defaults()", 'THEME_LAYOUT="" commit "$@"'):
    assert needle in cfg, "hexciri-shell-config: missing %r" % needle

with open(out + "/default/splash/ui/Mark.qml", encoding="utf-8") as f:
    mark = f.read()
for needle in ("property url picturePath", "property alias asynchronous", "readonly property bool loading",
               "readonly property real markBottom", "picturePath: \"file:///var/lib/hexciri/login/unlock-picture.png\""):
    assert needle in mark, "Mark.qml: missing %r" % needle
assert "omarchy" not in mark.lower(), "Mark.qml: leftover omarchy ref"
assert mark.count("{") == mark.count("}"), "Mark.qml: brace imbalance"

print("LockStatus.qml: 188 lines, Commons.WallClock, legacy style + resync")
print("LockView.qml: legacy style gate, lock.layout shapes, splash mark, clock, PlacedWidgets, blur")
print("Service.qml: lockConfig, ClockFormat, clock loader, shades, both views, resync")
print("WallClock moved to qs.Commons; clock Model.js tick helper removed")
print("shell-config lock layout/theme helpers, Mark.qml and hexciri-lock-screen present")
PYEOF

# ClockFormat.js behaviour (node, pure JS).
node - "$FORK_OUT" <<'JSEOF' || die "unit 199 ClockFormat.js validation failed"
const assert = require('node:assert/strict')
const path = require('node:path')
const fmt = require(path.join(process.argv[2], 'shell/plugins/lock/ClockFormat.js'))
assert.equal(fmt.timeFormat(null), '')
assert.equal(fmt.timeFormat({ layout: { center: ['hexciri.menu'] } }), '')
assert.equal(fmt.timeFormat({ layout: { center: [{ id: 'hexciri.clock', format: 'h:mm AP' }] } }), 'h:mm AP')
assert.equal(fmt.timeFormat({ layout: { center: [{ id: 'hexciri.clock', format: 'HH:mm' }] } }), 'HH:mm')
assert.equal(fmt.timeFormat({ layout: { center: [{ id: 'hexciri.clock', format: "HH 'o''clock' a" }] } }), 'h:mm AP')
assert.equal(fmt.timeFormat({ layout: { center: [{ id: 'hexciri.clock', format: 'ddd MMM d' }] } }), '')
assert.equal(fmt.timeFormat({ position: 'left', layout: { left: [{ id: 'hexciri.clock', format: 'h:mm', verticalFormat: 'h\na' }] } }), 'h:mm AP')
assert.equal(fmt.timeFormat({ layout: { center: [{ id: 'omarchy.clock', format: 'h:mm AP' }] } }), '')
console.log('ClockFormat.js: hexciri.clock formats validated')
JSEOF

# Deliverable shell syntax and lock-screen CLI behaviour (stubbed hexciri-shell).
bash -n "$FORK_OUT/bin/hexciri-lock-screen" || die "hexciri-lock-screen: bash -n failed"
bash -n "$FORK_OUT/bin/hexciri-shell-config" || die "hexciri-shell-config: bash -n failed"
_tmp="$(mktemp -d)"
trap 'rm -rf "$_tmp"' EXIT
mkdir -p "$_tmp/home" "$_tmp/state" "$_tmp/stub"
cat >"$_tmp/stub/hexciri-shell" <<'STUB'
#!/bin/bash
case "$*" in
  *"reloadConfig"*) exit 0 ;;
  *"listShellConfig"*) cat "$HOME/.config/hexciri/shell.json" 2>/dev/null && exit 0 ;;
  *) exit 0 ;;
esac
STUB
chmod +x "$_tmp/stub/hexciri-shell"
_run_lock() {
  HOME="$_tmp/home" XDG_STATE_HOME="$_tmp/state" HEXCIRI_PATH="$FORK_OUT" \
    PATH="$_tmp/stub:$FORK_OUT/bin:$PATH" bash "$FORK_OUT/bin/hexciri-lock-screen" "$@"
}
[ "$(_run_lock layout)" = "field" ] || die "lock-screen: default layout is not field"
_run_lock layout clock >/dev/null || die "lock-screen: layout clock failed"
[ "$(jq -r '.lock.layout' "$_tmp/home/.config/hexciri/shell.json")" = "clock" ] || die "lock-screen: layout clock not written"
[ "$(_run_lock layout)" = "clock" ] || die "lock-screen: layout clock not printed"
_run_lock blur off >/dev/null || die "lock-screen: blur off failed"
[ "$(jq -r '.lock.blur' "$_tmp/home/.config/hexciri/shell.json")" = "false" ] || die "lock-screen: blur off not written"
[ "$(_run_lock blur)" = "off" ] || die "lock-screen: blur off not printed"
[ "$(jq -r '.lock.layout' "$_tmp/home/.config/hexciri/shell.json")" = "clock" ] || die "lock-screen: blur clobbered layout"
_run_lock layout theme >/dev/null || die "lock-screen: layout theme failed"
_run_lock defaults >/dev/null || die "lock-screen: defaults failed"
[ "$(jq -r 'has("lock")' "$_tmp/home/.config/hexciri/shell.json")" = "false" ] || die "lock-screen: defaults kept lock"
if _run_lock layout nonsense >/dev/null 2>&1; then die "lock-screen: invalid layout accepted"; fi
if _run_lock blur maybe >/dev/null 2>&1; then die "lock-screen: invalid blur accepted"; fi
info "  lock screen styles: legacy plain/clock/line/corner + modern field/clock/corner/splash/theme"
