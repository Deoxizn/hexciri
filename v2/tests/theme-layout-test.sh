#!/usr/bin/env bash
# Theme layout/CLI/desktop-icons checks for #25194 + #25816.
# Usage: theme-layout-test.sh <FORK_OUT>
set -euo pipefail

FORK_OUT="${1:?usage: theme-layout-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
ROOT="$FORK_OUT"

fail() { echo "FAIL: $*" >&2; exit 1; }
need_file() { [ -f "$ROOT/$1" ] || fail "missing $1"; }

for f in \
  shell/services/ThemeLayout.js \
  shell/plugins/desktop-icons/DesktopIcons.qml \
  shell/plugins/desktop-icons/manifest.json \
  shell/plugins/bar/widgets/ActiveWindow.qml \
  bin/hexciri-desktop-icons \
  bin/hexciri-shell-config \
  shell/plugins/bar/widgets/MenuBar.qml \
  shell/plugins/bar/widgets/MenuBar.manifest.json \
  shell/plugins/bar/widgets/OpenWindows.qml \
  shell/Commons/MinimizedWindows.qml; do
  need_file "$f"
done
[ -x "$ROOT/bin/hexciri-desktop-icons" ] || fail "bin/hexciri-desktop-icons is not executable"

grep -Fq "ThemeLayout.lay(ownShellConfig, themeLayout, themeEdits[name])" "$ROOT/shell/shell.qml" || fail "shell.qml layout lay missing"
grep -Fq "ThemeLayout.split(payload, ownShellConfig, themeLayout, themeEdits[name])" "$ROOT/shell/shell.qml" || fail "shell.qml layout split missing"
grep -Fq "ThemeLayout.styled(config.bar)" "$ROOT/shell/shell.qml" || fail "shell.qml styled bar missing"
grep -Fq "function setShellConfig(from: string, config: string): string" "$ROOT/shell/shell.qml" || fail "shell.qml setShellConfig IPC missing"
grep -Fq "function setThemeAside(aside: string): void" "$ROOT/shell/shell.qml" || fail "shell.qml setThemeAside IPC missing"
grep -Fq 'themeLayoutFile' "$ROOT/shell/shell.qml" || fail "shell.qml themeLayoutFile missing"
grep -Fq 'themEditsFile' "$ROOT/shell/shell.qml" && fail "typo themEditsFile" || true
grep -Fq 'themeEditsFile' "$ROOT/shell/shell.qml" || fail "shell.qml themeEditsFile missing"
grep -Fq '"id": "hexciri.desktop-icons"' "$ROOT/shell/plugins/desktop-icons/manifest.json" || fail "desktop-icons manifest id missing"
grep -Fq 'minLabelWidth' "$ROOT/shell/plugins/bar/widgets/ActiveWindow.qml" || fail "ActiveWindow minLabelWidth missing"
grep -Fq 'tooltipHovered' "$ROOT/shell/plugins/bar/widgets/ActiveWindow.qml" || fail "ActiveWindow tooltipHovered missing"
grep -Fq '"desktopIcons.home"' "$ROOT/default/i18n/en/shell.json" || fail "desktopIcons i18n keys missing"
grep -Fq '"menuBar.hexciriMenu"' "$ROOT/default/i18n/en/shell.json" || fail "menuBar i18n keys missing"
grep -Fq 'setting("app", "start") !== "end"' "$ROOT/shell/plugins/bar/widgets/MenuBar.qml" || fail "MenuBar app=end hunk missing"
grep -Fq 'hexciri.menu-bar' "$ROOT/shell/plugins/bar/widgets/MenuBar.qml" || fail "MenuBar moduleName fork id missing"
grep -Fq 'singleton MinimizedWindows 1.0 MinimizedWindows.qml' "$ROOT/shell/Commons/qmldir" || fail "Commons/qmldir MinimizedWindows missing"
grep -Fq 'shown_config' "$ROOT/bin/hexciri-bar" || fail "hexciri-bar does not read shown_config"
grep -Fq 'shown_config' "$ROOT/bin/hexciri-dock" || fail "hexciri-dock does not read shown_config"
grep -Fq 'commit_defaults bar' "$ROOT/bin/hexciri-bar" || fail "hexciri-bar defaults missing commit_defaults"
grep -Fq 'commit_defaults dock' "$ROOT/bin/hexciri-dock" || fail "hexciri-dock defaults missing commit_defaults"
grep -Fq 'setShellConfig' "$ROOT/bin/hexciri-shell-config" || fail "shell-config commit loop missing"
grep -Fq 'setThemeAside true' "$ROOT/bin/hexciri-migrate" || fail "hexciri-migrate setThemeAside guard missing"
grep -Fq 'shell_ipc shell reloadConfig' "$ROOT/bin/hexciri-theme-set" || fail "hexciri-theme-set reloadConfig missing"
if grep -rn 'omarchy\|Omarchy' "$ROOT/shell/plugins/desktop-icons" 2>/dev/null | grep -q .; then
  fail "omarchy reference leaked into desktop-icons"
fi
for q in "$ROOT/shell/plugins/desktop-icons/DesktopIcons.qml" "$ROOT/shell/plugins/bar/widgets/ActiveWindow.qml" "$ROOT/shell/shell.qml"; do
  o=$(tr -cd '{' < "$q" | wc -c); c=$(tr -cd '}' < "$q" | wc -c)
  [ "$o" = "$c" ] || fail "unbalanced braces in $q ($o open, $c close)"
done

node - "$FORK_OUT" <<'JS' || fail "ThemeLayout.js tests failed"
const assert = require('node:assert/strict')
const path = require('node:path')
const { lay, split, styled } = require(path.join(process.argv[2], 'shell/services/ThemeLayout.js'))
const copy = value => JSON.parse(JSON.stringify(value))

const own = {
  version: 1, idle: { lock: 300 }, plugins: [{ id: 'acme.panel' }],
  bar: { id: 'acme.bar', position: 'top', transparent: false, layout: {
    left: ['hexciri.menu', { id: 'acme.vpn' }],
    center: [{ id: 'hexciri.clock', format: 'HH:mm', weekStartDay: 1 }],
    right: [{ id: 'hexciri.elsewhen', cities: ['Oslo'] }, { id: 'hexciri.weather', source: '~/x.qml' }],
  } },
  dock: { position: 'left', autohide: true, pinned: ['a'] },
}
const theme = {
  bar: { id: null, position: 'bottom', background: 'opaque', transparent: null, layout: {
    left: [{ id: 'hexciri.menu', label: 'Start' }, { id: 'hexciri.weather' }], center: [],
    right: [{ id: 'hexciri.elsewhen' }, { id: 'hexciri.clock', format: 'h:mm AP' }],
  } },
  dock: { visibility: 'off', autohide: null },
  desktop: { side: 'left' },
}
const before = copy([own, theme])
const shown = lay(own, theme)
assert.deepEqual(shown, {
  version: 1, idle: { lock: 300 }, plugins: [{ id: 'acme.panel' }],
  bar: { position: 'bottom', background: 'opaque', layout: {
    left: [{ id: 'hexciri.menu', label: 'Start' }, { id: 'hexciri.weather' }], center: [],
    right: [{ id: 'hexciri.elsewhen', cities: ['Oslo'] }, { id: 'hexciri.clock', format: 'h:mm AP', weekStartDay: 1 }],
  } },
  dock: { position: 'left', pinned: ['a'], visibility: 'off' },
  desktop: { side: 'left' },
})
assert.deepEqual(lay(own, {}), own)
assert.deepEqual(split(shown, own, theme), { own, edits: { bar: {}, dock: {}, desktop: {} } })

const pinned = copy(shown)
pinned.dock.pinned.push('b'); pinned.dock.visibility = 'always'; pinned.idle.lock = 9
assert.deepEqual(split(pinned, own, theme), {
  own: { ...own, idle: { lock: 9 }, dock: { ...own.dock, pinned: ['a', 'b'] } }, edits: { bar: {}, dock: { visibility: 'always' }, desktop: {} },
})

const edits = { bar: { position: 'left' } }
const light = { dock: { visibility: 'off' } }
assert.deepEqual(lay(own, light, edits).bar, own.bar)
assert.deepEqual(split(lay(own, light, edits), own, light, edits), { own, edits: { ...edits, dock: {} } })
assert.deepEqual([own, theme], before, 'nothing is changed in place')

const styling = { bar: { widgets: [{ id: 'hexciri.clock', format: 'h:mm AP' }, { id: 'hexciri.menu', label: 'x' }] } }
const plainBar = lay(own, styling)
assert.deepEqual(split(plainBar, own, styling), { own, edits: { bar: {} } })
assert.deepEqual(styled(plainBar.bar).layout, {
  ...own.bar.layout, left: [{ id: 'hexciri.menu', label: 'x' }, { id: 'acme.vpn' }], center: [{ id: 'hexciri.clock', format: 'h:mm AP', weekStartDay: 1 }],
})
assert.deepEqual(plainBar.bar.layout, own.bar.layout, 'what is saved has no styles')
console.log('ThemeLayout: lay/split/styled validated')
JS

bash -n "$ROOT/bin/hexciri-desktop-icons" || fail "hexciri-desktop-icons: bash -n failed"
bash -n "$ROOT/bin/hexciri-shell-config" || fail "hexciri-shell-config: bash -n failed"
bash -n "$ROOT/bin/hexciri-bar" || fail "hexciri-bar: bash -n failed"
bash -n "$ROOT/bin/hexciri-dock" || fail "hexciri-dock: bash -n failed"
bash -n "$ROOT/bin/hexciri-migrate" || fail "hexciri-migrate: bash -n failed"
bash -n "$ROOT/bin/hexciri-theme-set" || fail "hexciri-theme-set: bash -n failed"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/home/.local/state/hexciri/current/theme/unpacked" "$tmp/stub"
cp "$FORK_OUT/config/shell.json" "$tmp/home/.config/hexciri/shell.json" 2>/dev/null || { mkdir -p "$tmp/home/.config/hexciri"; cp "$FORK_OUT/config/shell.json" "$tmp/home/.config/hexciri/shell.json"; }
cat > "$tmp/stub/hexciri-shell" <<'STUB'
#!/bin/bash
case "$1 $2" in
  "shell listShellConfig")
    cat "$HOME/.local/state/hexciri/current/shown.json" 2>/dev/null || cat "$HOME/.config/hexciri/shell.json"
    ;;
  "shell setShellConfig")
    printf '%s\n' "$4" > "$HOME/.local/state/hexciri/current/shown.json"
    echo ok
    ;;
  "shell reloadConfig") exit 0 ;;
  *) exit 0 ;;
esac
STUB
chmod +x "$tmp/stub/hexciri-shell"
run() {
  HOME="$tmp/home" XDG_STATE_HOME="$tmp/home/.local/state" HEXCIRI_PATH="$FORK_OUT" \
    PATH="$tmp/stub:$FORK_OUT/bin:$PATH" "$@"
}
# Without a theme layout the direct fallback reads/writes the user's file.
[ "$(run hexciri-desktop-icons)" = "off" ] || fail "desktop-icons default side not off"
run hexciri-desktop-icons left home trash >/dev/null || fail "desktop-icons left failed"
jq -e '.desktop == { side: "left", icons: ["home", "trash"] }' "$tmp/home/.config/hexciri/shell.json" >/dev/null || fail "desktop-icons write failed"
[ "$(run hexciri-dock position)" = "$(jq -r '.dock.position // "bottom"' "$FORK_OUT/config/shell.json")" ] || fail "dock position default mismatch"
run hexciri-dock position left >/dev/null || fail "dock position write failed"
[ "$(run hexciri-dock position)" = "left" ] || fail "dock position readback failed"
# With a theme layout, reads come from the shell's shown config and commit goes through setShellConfig.
cp "$tmp/home/.config/hexciri/shell.json" "$tmp/home/.local/state/hexciri/current/shown.json"
echo mine > "$tmp/home/.local/state/hexciri/current/theme.name"
printf '{"bar":{"position":"bottom"}}\n' > "$tmp/home/.local/state/hexciri/current/theme/unpacked/shell.json"
jq '.bar.position = "bottom" | .dock.position = "left"' "$tmp/home/.local/state/hexciri/current/shown.json" > "$tmp/home/.local/state/hexciri/current/shown.json.tmp"
mv "$tmp/home/.local/state/hexciri/current/shown.json.tmp" "$tmp/home/.local/state/hexciri/current/shown.json"
[ "$(run hexciri-bar position)" = "bottom" ] || fail "bar position does not read shown_config"
run hexciri-dock position top >/dev/null || fail "dock commit with theme layout failed"
jq -e '.dock.position == "top"' "$tmp/home/.local/state/hexciri/current/shown.json" >/dev/null || fail "setShellConfig did not receive updated config"
[ "$(jq -r '.dock.position' "$tmp/home/.config/hexciri/shell.json")" = "left" ] || fail "theme commit should not rewrite the user's dock position"
# Dropping the theme's dock edits keeps bar edits, and defaults writes the user's own file.
printf '{"mine":{"dock":{"visibility":"always"},"bar":{"position":"left"}},"other":{"dock":{"visibility":"always"}}}\n' > "$tmp/home/.local/state/hexciri/theme-layout-edits.json"
HOME="$tmp/home" XDG_STATE_HOME="$tmp/home/.local/state" HEXCIRI_PATH="$FORK_OUT" PATH="$tmp/stub:$FORK_OUT/bin:$PATH" hexciri-dock defaults >/dev/null || fail "dock defaults with theme edits failed"
jq -e '.mine == {"bar":{"position":"left"}} and .other.dock.visibility == "always"' "$tmp/home/.local/state/hexciri/theme-layout-edits.json" >/dev/null || fail "dock defaults did not drop only this theme's dock edits"
echo "theme layout/CLI/desktop-icons checks passed"
