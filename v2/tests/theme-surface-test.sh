#!/usr/bin/env bash
# Surface token/border/texture/picture checks for #25197 + #25575.
# Usage: theme-surface-test.sh <FORK_OUT>
set -euo pipefail

FORK_OUT="${1:?usage: theme-surface-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
ROOT="$FORK_OUT"
fail() { echo "FAIL: $*" >&2; exit 1; }
need_file() { [ -f "$ROOT/$1" ] || fail "missing $1"; }

for f in \
  shell/Commons/Border.qml shell/Commons/BorderGeometry.js shell/Commons/Color.qml shell/Commons/Style.qml \
  shell/Ui/BarChip.qml shell/Ui/WheelScroll.qml shell/Ui/BorderOverlay.qml shell/Ui/BorderSurface.qml \
  shell/Ui/Button.qml shell/Ui/TextField.qml shell/Ui/NumberField.qml shell/Ui/PopupCard.qml shell/Ui/KeyboardPanel.qml \
  shell/plugins/background/Background.qml shell/plugins/bar/Bar.qml shell/plugins/bar/widgets/Workspaces.qml \
  shell/plugins/clipboard/Clipboard.qml shell/plugins/emojis/Emojis.qml shell/plugins/menu/Menu.qml \
  shell/plugins/menu/BarWidget.qml shell/plugins/notifications/Delivery.js shell/plugins/notifications/Service.qml \
  shell/plugins/notifications/Toast.qml shell/plugins/osd/Osd.qml shell/Ui/OsdCard.qml \
  shell/plugins/polkit/PolkitAgent.qml shell/plugins/reminders/ReminderFlow.qml \
  shell/plugins/panels/monitor/Panel.qml shell/plugins/dock/AppGrid.qml shell/plugins/dock/DockWindow.qml; do
  need_file "$f"
done
grep -Fq 'function bevelColors(value)' "$ROOT/shell/Commons/BorderGeometry.js" || fail "BorderGeometry.bevelColors missing"
grep -Fq 'function bevelRings(colors)' "$ROOT/shell/Commons/BorderGeometry.js" || fail "BorderGeometry.bevelRings missing"
grep -Fq 'function stripes(value)' "$ROOT/shell/Commons/BorderGeometry.js" || fail "BorderGeometry.stripes missing"
grep -Fq '!!spec.image' "$ROOT/shell/Commons/BorderGeometry.js" || fail "BorderGeometry.needsOverlay image missing"
grep -Fq 'function controlSpecOr(token, spec)' "$ROOT/shell/Commons/Border.qml" || fail "Border.controlSpecOr missing"
grep -Fq 'function barItemSpec(token)' "$ROOT/shell/Commons/Border.qml" || fail "Border.barItemSpec missing"
grep -Fq 'function texture(section)' "$ROOT/shell/Commons/Border.qml" || fail "Border.texture missing"
grep -Fq 'frame-image' "$ROOT/shell/Commons/Border.qml" || fail "Border frame-image missing"
grep -Fq 'function controlFill(state)' "$ROOT/shell/Commons/Color.qml" || fail "Color.controlFill missing"
grep -Fq 'Geometry.bevelColors(value)' "$ROOT/shell/Commons/Color.qml" || fail "Color firstColorToken bevel missing"
grep -Fq 'readonly property int frame' "$ROOT/shell/Commons/Style.qml" || fail "Style.bar.frame missing"
grep -Fq 'BarChip 1.0 BarChip.qml' "$ROOT/shell/Ui/qmldir" || fail "Ui/qmldir BarChip missing"
grep -Fq 'WheelScroll 1.0 WheelScroll.qml' "$ROOT/shell/Ui/qmldir" || fail "Ui/qmldir WheelScroll missing"
grep -Fq 'property var texture: null' "$ROOT/shell/Ui/BorderSurface.qml" || fail "BorderSurface texture missing"
grep -Fq 'BorderImage' "$ROOT/shell/Ui/BorderOverlay.qml" || fail "BorderOverlay frame image missing"
grep -Fq 'root._bevel' "$ROOT/shell/Ui/BorderOverlay.qml" || fail "BorderOverlay bevel missing"
grep -Fq 'Border.controlSpecOr' "$ROOT/shell/Ui/TextField.qml" || fail "TextField field border token missing"
grep -Fq 'Commons.Color.controlFill' "$ROOT/shell/Ui/Button.qml" || fail "Button control fill missing"
grep -Fq 'texture: Border.texture("notifications")' "$ROOT/shell/plugins/notifications/Toast.qml" || fail "Toast texture missing"
grep -Fq 'texture: Border.texture("menu")' "$ROOT/shell/plugins/menu/Menu.qml" || fail "Menu texture missing"
grep -Fq 'texture: Border.texture("popups")' "$ROOT/shell/Ui/PopupCard.qml" || fail "PopupCard texture missing"
grep -Fq 'texture: Border.texture("polkit")' "$ROOT/shell/plugins/polkit/PolkitAgent.qml" || fail "Polkit texture missing"
grep -Fq 'readonly property string art' "$ROOT/shell/plugins/menu/Menu.qml" || fail "Menu art missing"
grep -Fq 'readonly property bool themeMark' "$ROOT/shell/plugins/menu/BarWidget.qml" || fail "menu BarWidget theme mark missing"
grep -Fq 'readonly property string picture' "$ROOT/shell/plugins/bar/widgets/Workspaces.qml" || fail "Workspaces picture missing"
grep -Fq 'readonly property string position: String(shell?.shellConfig?.osd?.position' "$ROOT/shell/plugins/osd/Osd.qml" || fail "Osd position missing"
grep -Fq 'bottom: (position === "bottom"' "$ROOT/shell/plugins/notifications/Delivery.js" || fail "Delivery deckMargins bottom missing"
grep -Fq 'readonly property bool atBottom: corner.startsWith("bottom")' "$ROOT/shell/plugins/notifications/Service.qml" || fail "notifications corner missing"
grep -Fq 'texture: Border.texture("dock")' "$ROOT/shell/plugins/dock/DockWindow.qml" || fail "DockWindow dock texture missing"
grep -Fq 'Border.texture("menu")' "$ROOT/shell/plugins/dock/AppGrid.qml" || fail "AppGrid menu texture missing"
grep -Fq 'Style.bar.frame' "$ROOT/shell/plugins/desktop-icons/DesktopIcons.qml" || fail "DesktopIcons frame margin missing"
grep -Fq 'Style.bar.frame' "$ROOT/shell/plugins/background/Background.qml" || fail "Background bar frame missing"
if grep -rn 'omarchy\|Omarchy' "$ROOT/shell/Ui/BarChip.qml" "$ROOT/shell/Ui/WheelScroll.qml" 2>/dev/null | grep -q .; then
  fail "omarchy reference leaked into new Ui files"
fi

for q in \
  "$ROOT/shell/Commons/Border.qml" "$ROOT/shell/Commons/Color.qml" "$ROOT/shell/Commons/Style.qml" \
  "$ROOT/shell/Ui/BarChip.qml" "$ROOT/shell/Ui/WheelScroll.qml" "$ROOT/shell/Ui/BorderOverlay.qml" \
  "$ROOT/shell/Ui/BorderSurface.qml" "$ROOT/shell/Ui/Button.qml" "$ROOT/shell/Ui/TextField.qml" \
  "$ROOT/shell/Ui/NumberField.qml" "$ROOT/shell/Ui/PopupCard.qml" "$ROOT/shell/Ui/KeyboardPanel.qml" \
  "$ROOT/shell/plugins/background/Background.qml" "$ROOT/shell/plugins/bar/Bar.qml" \
  "$ROOT/shell/plugins/bar/widgets/Workspaces.qml" "$ROOT/shell/plugins/clipboard/Clipboard.qml" \
  "$ROOT/shell/plugins/emojis/Emojis.qml" "$ROOT/shell/plugins/menu/Menu.qml" \
  "$ROOT/shell/plugins/menu/BarWidget.qml" "$ROOT/shell/plugins/notifications/Toast.qml" \
  "$ROOT/shell/plugins/osd/Osd.qml" "$ROOT/shell/Ui/OsdCard.qml" \
  "$ROOT/shell/plugins/polkit/PolkitAgent.qml" "$ROOT/shell/plugins/reminders/ReminderFlow.qml" \
  "$ROOT/shell/plugins/panels/monitor/Panel.qml" "$ROOT/shell/plugins/dock/AppGrid.qml" \
  "$ROOT/shell/plugins/dock/DockWindow.qml" "$ROOT/shell/plugins/desktop-icons/DesktopIcons.qml"; do
  o=$(tr -cd '{' < "$q" | wc -c); c=$(tr -cd '}' < "$q" | wc -c)
  [ "$o" = "$c" ] || fail "unbalanced braces in $q ($o open, $c close)"
done

node - "$FORK_OUT" <<'JS' || fail "BorderGeometry surface tests failed"
const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')
const source = fs.readFileSync(process.argv[2] + '/shell/Commons/BorderGeometry.js', 'utf8').replace(/^\.pragma library\s*/m, '')
const ctx = { Qt: { rgba: (r, g, b, a) => ({ r, g, b, a }) } }
vm.createContext(ctx)
vm.runInContext(source, ctx)
for (const [value, rings] of [
  ['bevel(#fff #000)', [{ light: '#fff', dark: '#000' }]],
  ['bevel(#fff #ddd #888 #000)', [{ light: '#fff', dark: '#000' }, { light: '#ddd', dark: '#888' }]],
  ['bevel(#fff #888 #000)', []],
  ['#fff #000 45deg', []],
]) assert.equal(JSON.stringify(ctx.bevelRings(ctx.bevelColors(value))), JSON.stringify(rings), value)
for (const [value, size] of [['stripes(#ffffff #eeeeee)', 1], ['stripes(#ffffff #eeeeee 2)', 2], ['stripes(#ffffff red 2)', undefined], ['stripes(#ffffff #eeeeee 0)', undefined]])
  assert.equal(ctx.stripes(value)?.size, size, value)
assert.equal(ctx.needsOverlay({ widths: { top: 1, right: 1, bottom: 1, left: 1 }, gradient: { enabled: false }, bevel: [], image: 'file:///x.png' }), true)
assert.equal(ctx.needsOverlay({ widths: { top: 1, right: 1, bottom: 1, left: 1 }, gradient: { enabled: false }, bevel: [], image: '' }), false)
assert.equal(ctx.needsOverlay({ widths: { top: 1, right: 1, bottom: 1, left: 1 }, gradient: { enabled: false }, bevel: ['#fff', '#000'], image: '' }), true)
assert.equal(ctx.needsOverlay({ widths: { top: 0, right: 0, bottom: 0, left: 0 }, gradient: { enabled: true }, bevel: [], image: 'x' }), false)
console.log('BorderGeometry: bevel/stripes/image overlay validated')
JS

echo "theme surface/border/frames checks passed"
