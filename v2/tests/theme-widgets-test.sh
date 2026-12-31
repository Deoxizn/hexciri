#!/usr/bin/env bash
# Static + pure-JS checks for the theme widget/lock/background helpers
# (#24989 #25590 #25613). Usage: theme-widgets-test.sh <FORK_OUT>
set -euo pipefail

FORK_OUT="${1:?usage: theme-widgets-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
SHELL="$FORK_OUT/shell"

fail() { echo "FAIL: $*" >&2; exit 1; }
need_file() { [ -f "$SHELL/$1" ] || fail "missing shell/$1"; }

for f in \
  Commons/Util.qml Commons/Color.qml Commons/Style.qml Commons/qmldir Commons/WallClock.qml \
  Ui/PlacedWidgets.qml Ui/qmldir \
  plugins/desktop-widgets/DesktopWidgets.qml plugins/desktop-widgets/manifest.json \
  plugins/background/Background.qml; do
  need_file "$f"
done
[ -f "$FORK_OUT/default/splash/ui/Mark.qml" ] || fail "missing default/splash/ui/Mark.qml"

grep -Fq "function widgetList(value)" "$SHELL/Commons/Util.qml" || fail "Util.widgetList missing"
grep -Fq "function placed(spec, width, height, area)" "$SHELL/Commons/Util.qml" || fail "Util.placed missing"
grep -Fq "function standout(colors, shades, item, area)" "$SHELL/Commons/Util.qml" || fail "Util.standout missing"
grep -Fq "function luminance(color)" "$SHELL/Commons/Util.qml" || fail "Util.luminance missing"
grep -Fq "Qt.atob" "$SHELL/Commons/Util.qml" || fail "fork Util.decodeBase64 behaviour lost"
grep -Fq "property color splashForeground" "$SHELL/Commons/Color.qml" || fail "Color.splashForeground missing"
grep -Fq "property color splashBackground" "$SHELL/Commons/Color.qml" || fail "Color.splashBackground missing"
grep -Fq "property color splashAccent" "$SHELL/Commons/Color.qml" || fail "Color.splashAccent missing"
grep -Fq "splashAccent = named.splash_accent || accent" "$SHELL/Commons/Color.qml" || fail "Color splash colors not loaded"
grep -Fq "property int themeRevision: 0" "$SHELL/Commons/Color.qml" || fail "Color.themeRevision missing"
grep -Fq "themeRevision++" "$SHELL/Commons/Color.qml" || fail "Color.themeRevision not bumped"
grep -Fq "function themeFontUrl(folder, file)" "$SHELL/Commons/Style.qml" || fail "Style.themeFontUrl missing"
grep -Fq "property FontLoader themeFont" "$SHELL/Commons/Style.qml" || fail "Style.themeFont missing"
grep -Fq "readonly property string proseFamily" "$SHELL/Commons/Style.qml" || fail "Style.font.proseFamily missing"
grep -Fq "readonly property string iconFamily" "$SHELL/Commons/Style.qml" || fail "Style.bar.iconFamily missing"
grep -Fq "WallClock 1.0 WallClock.qml" "$SHELL/Commons/qmldir" || fail "Commons/qmldir WallClock missing"
grep -Fq "PlacedWidgets 1.0 PlacedWidgets.qml" "$SHELL/Ui/qmldir" || fail "Ui/qmldir PlacedWidgets missing"
grep -Fq '"id": "hexciri.desktop-widgets"' "$SHELL/plugins/desktop-widgets/manifest.json" || fail "desktop-widgets manifest id missing"
grep -Fq 'hexciri.media' "$SHELL/plugins/desktop-widgets/DesktopWidgets.qml" || fail "desktop-widgets media service id missing"
grep -Fq 'hexciri.background' "$SHELL/plugins/desktop-widgets/DesktopWidgets.qml" || fail "desktop-widgets background service id missing"
grep -Fq 'hexciri-desktop-widgets' "$SHELL/plugins/desktop-widgets/DesktopWidgets.qml" || fail "desktop-widgets namespace missing"
grep -Fq 'property var shades: null' "$SHELL/plugins/background/Background.qml" || fail "Background.shades missing"
grep -Fq 'readonly property string shadesKey' "$SHELL/plugins/background/Background.qml" || fail "Background.shadesKey missing"
grep -Fq 'function readShades()' "$SHELL/plugins/background/Background.qml" || fail "Background.readShades missing"
grep -Fq 'id: shadesProc' "$SHELL/plugins/background/Background.qml" || fail "Background.shadesProc missing"
grep -Fq 'signature: probedSig' "$SHELL/plugins/background/Background.qml" || fail "Background native signature missing"
grep -Fq "stat -Lc '%y:%s:%i'" "$SHELL/plugins/background/Background.qml" || fail "Background sizeProbe signature command missing"
if grep -rn 'omarchy\|Omarchy' "$SHELL/Ui/PlacedWidgets.qml" "$SHELL/plugins/desktop-widgets" 2>/dev/null | grep -q .; then
  fail "omarchy reference leaked into new widget files"
fi

for q in \
  "$SHELL/Commons/Util.qml" "$SHELL/Commons/Color.qml" "$SHELL/Commons/Style.qml" \
  "$SHELL/Ui/PlacedWidgets.qml" "$SHELL/plugins/desktop-widgets/DesktopWidgets.qml" \
  "$SHELL/plugins/background/Background.qml" "$FORK_OUT/default/splash/ui/Mark.qml"; do
  o=$(tr -cd '{' < "$q" | wc -c); c=$(tr -cd '}' < "$q" | wc -c)
  [ "$o" = "$c" ] || fail "unbalanced braces in $q ($o open, $c close)"
done

python3 - "$FORK_OUT" <<'PY' || fail "widget manifest/JSON check failed"
import json, sys
root = sys.argv[1]
with open(root + "/shell/plugins/desktop-widgets/manifest.json", encoding="utf-8") as f:
    m = json.load(f)
assert m["schemaVersion"] == 1 and m["id"] == "hexciri.desktop-widgets"
assert m["kinds"] == ["service"] and m["entryPoints"]["service"] == "DesktopWidgets.qml"
print("desktop-widgets manifest: service contract present")
PY

node - "$FORK_OUT" <<'JS' || fail "Util/Style pure-JS tests failed"
const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')

const root = process.argv[2]
const utilQml = fs.readFileSync(`${root}/shell/Commons/Util.qml`, 'utf8')
const ctx = {
  Qt: {
    color: (hex) => {
      const [a, r, g, b] = hex.slice(1).padStart(8, 'f').match(/../g).map((channel) => parseInt(channel, 16) / 255)
      return { a, r, g, b }
    },
    point: (x, y) => ({ x, y }),
  },
  Style: { effectiveSpacingScale: 1 },
}
for (const name of ['clamp', 'isPlainObject', 'widgetList', 'luminance', 'standout', 'placed'])
  vm.runInNewContext(utilQml.match(new RegExp(`function ${name}\\([\\s\\S]*?\\n  \\}`))[0], ctx)

// Dark in the middle left, light elsewhere, and the outer columns cut off on a square screen.
const shades = { columns: 4, rows: 2, light: [1, 0, 1, 0, 1, 0, 1, 0] }
const square = { width: 100, height: 100 }
const pick = (x, colors = ['#000000', '#ffffff']) => ctx.standout(colors, shades, { x, y: 10, width: 30, height: 20 }, square)
assert.equal(pick(5), '#ffffff')
assert.equal(pick(60), '#000000')
assert.equal(pick(5, ['#000000']), '#000000')
assert.equal(pick(5, ['#00ffffff', '#ffff00']), '#ffff00')
assert.equal(ctx.standout(['#000000', '#ffffff'], null, { x: 5, y: 10, width: 30, height: 20 }, square), '#000000')

assert.equal(JSON.stringify(ctx.widgetList([{ id: 'clock' }, null, 3, [], { id: 'date' }])), JSON.stringify([{ id: 'clock' }, { id: 'date' }]))
assert.equal(JSON.stringify(ctx.widgetList('nope')), '[]')
assert.equal(JSON.stringify(ctx.placed({ position: 'top-left', offset: [4, 6] }, 20, 10, { width: 100, height: 50 })), JSON.stringify({ x: 4, y: 6 }))
assert.equal(JSON.stringify(ctx.placed({ position: 'bottom-right' }, 20, 10, { width: 100, height: 50 })), JSON.stringify({ x: 80, y: 40 }))
assert.equal(JSON.stringify(ctx.placed({}, 20, 10, { width: 100, height: 50 })), JSON.stringify({ x: 40, y: 20 }))

const styleQml = fs.readFileSync(`${root}/shell/Commons/Style.qml`, 'utf8')
const styleCtx = { Quickshell: { env: (name) => name === 'HOME' ? '/home/u' : '' } }
vm.runInNewContext(styleQml.match(/function themeFontUrl\([\s\S]*?\n  \}/)[0], styleCtx)
assert.equal(styleCtx.themeFontUrl('fonts-ab12', 'Écran.ttf'),
  'file:///home/u/.local/state/hexciri/current/theme/fonts-ab12/%C3%89cran.ttf')
assert.equal(styleCtx.themeFontUrl('', 'Écran.ttf'), '')
assert.equal(styleCtx.themeFontUrl('fonts-ab12', '../evil.ttf'), '')
assert.equal(styleCtx.themeFontUrl('fonts-ab12', 'font.woff2'), '')
console.log('Util.widgetList/placed/standout/luminance + Style.themeFontUrl validated')
JS

echo "theme widget/lock/background checks passed"
